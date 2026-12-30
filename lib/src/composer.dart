// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyComposer: the typing box. This file is what an app hands in and what
// the box decides from it. Where everything stands and how it moves is in
// composer_box.dart, the files are in composer_tray.dart and the list is in
// composer_shelf.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/attachment_tile.dart' show CloudyAttachmentState;
import 'package:cloudy_xui/src/block.dart' show CloudySlot;
import 'package:cloudy_xui/src/composer_box.dart';
import 'package:cloudy_xui/src/composer_controller.dart';
import 'package:cloudy_xui/src/composer_keyboard.dart';
import 'package:cloudy_xui/src/composer_paint.dart';
import 'package:cloudy_xui/src/composer_shelf.dart';
import 'package:cloudy_xui/src/composer_sign.dart';
import 'package:cloudy_xui/src/composer_tool.dart';
import 'package:cloudy_xui/src/composer_tray.dart';
import 'package:cloudy_xui/src/dictation.dart';
import 'package:cloudy_xui/src/dictation_row.dart';
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/field_box.dart'
    show CloudyFieldHint, CloudyTextLine;
import 'package:cloudy_xui/src/flight.dart';
import 'package:cloudy_xui/src/foot.dart' show CloudyFootBlock, CloudyFootPlace;
import 'package:cloudy_xui/src/foot_fold.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/input.dart';
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/send_button.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What a screen reader calls the button of a [CloudyComposer].
@immutable
class CloudyComposerWords {
  /// Constructs the words.
  const CloudyComposerWords({
    // PLACEHOLDER(copy)
    this.send = 'Send',
    // PLACEHOLDER(copy)
    this.stop = 'Stop',
  });

  /// The arrow.
  final String send;

  /// The square.
  final String stop;
}

/// How one file of a box stands, for [CloudyComposerLine.files]. `why` is the
/// sentence of one that is refused: 'Too large. The most is 30 MB.'
typedef CloudyFileStand = ({
  String name,
  CloudyAttachmentState state,
  String? why,
});

String _oneFailed(String name) => '$name did not load.';
String _oneExpired(String name) => '$name has expired.';
String _oneRefused(String name) => '$name cannot be sent.';
String _manyFailed(int count) => '$count files did not load.';
String _manyExpired(int count) => '$count files have expired.';

/// What a [CloudyComposerLine.files] says.
@immutable
class CloudyFilesWords {
  /// Constructs the words.
  const CloudyFilesWords({
    // PLACEHOLDER(copy)
    this.failed = _oneFailed,
    // PLACEHOLDER(copy)
    this.expired = _oneExpired,
    // PLACEHOLDER(copy)
    this.refused = _oneRefused,
    // PLACEHOLDER(copy)
    this.manyFailed = _manyFailed,
    // PLACEHOLDER(copy)
    this.manyExpired = _manyExpired,
    // PLACEHOLDER(copy)
    this.retry = 'Try again',
    // PLACEHOLDER(copy)
    this.remove = 'Remove',
    // PLACEHOLDER(copy)
    this.removeAll = 'Remove all',
  });

  /// Of the one that did not come, by its name.
  final String Function(String name) failed;

  /// Of the one that was there and is not any more.
  final String Function(String name) expired;

  /// Of the one that cannot go, where nobody said why.
  final String Function(String name) refused;

  /// Of several that did not come, some of which may have expired.
  final String Function(int count) manyFailed;

  /// Of several that have all expired.
  final String Function(int count) manyExpired;

  /// Brings them once more.
  final String retry;

  /// Takes out the one the line speaks of.
  final String remove;

  /// Takes out all of those.
  final String removeAll;
}

/// The one line on top of a [CloudyComposer]: what is wrong, and the way out.
///
/// ```dart
/// line: refused == null
///     ? null
///     : CloudyComposerLine('Not sent. desktop is busy.'),
/// ```
///
/// What is wrong with the files of the box says [CloudyComposerLine.files].
class CloudyComposerLine extends StatelessWidget {
  /// The line saying [words].
  const CloudyComposerLine(
    this.words, {
    super.key,
    this.tone = CloudyTone.stopped,
    this.action,
    this.onAction,
  });

  /// What keeps the message from going because of its [files], and the one way
  /// out of it; null while nothing does.
  ///
  /// [off] is why the box takes no files any more, while there are some in it.
  /// Then come those another try can bring, all of them with [onRetry], then
  /// the ones that cannot go. [onRemove] takes out the ones the line speaks of.
  ///
  /// ```dart
  /// line: CloudyComposerLine.files(
  ///   [for (final f in files) (name: f.name, state: f.state, why: f.why)],
  ///   onRetry: uploads.loadAgain,
  ///   onRemove: uploads.removeRefused,
  /// ),
  /// ```
  static CloudyComposerLine? files(
    Iterable<CloudyFileStand> files, {
    String? off,
    VoidCallback? onRetry,
    VoidCallback? onRemove,
    CloudyFilesWords words = const CloudyFilesWords(),
  }) {
    String remove(int count) => count > 1 ? words.removeAll : words.remove;
    if (off != null && files.isNotEmpty) {
      return CloudyComposerLine(
        off,
        action: remove(files.length),
        onAction: onRemove,
      );
    }
    final again = [...files.where((file) => file.state.retries)];
    if (again.isNotEmpty) {
      final expired = again.every(
        (file) => file.state == CloudyAttachmentState.expired,
      );
      final CloudyFilesWords(:manyFailed, :manyExpired) = words;
      return CloudyComposerLine(
        again.length > 1
            ? (expired ? manyExpired : manyFailed)(again.length)
            : (expired ? words.expired : words.failed)(again.first.name),
        action: words.retry,
        onAction: onRetry,
      );
    }
    final refused = [...files.where((file) => file.state.blocks)];
    if (refused.isEmpty) return null;
    return CloudyComposerLine(
      refused.first.why ?? words.refused(refused.first.name),
      action: remove(refused.length),
      onAction: onRemove,
    );
  }

  /// One short sentence.
  final String words;

  /// How bad it is: [CloudyTone.stopped] in red, [CloudyTone.needsYou] in
  /// amber, any other one quiet and without the sign.
  final CloudyTone tone;

  /// The word that puts it right: 'Allow'.
  final String? action;

  /// Runs on a press of [action].
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final (ink, sign) = switch (tone) {
      CloudyTone.stopped => (p.dangerText, true),
      CloudyTone.needsYou => (p.warning, true),
      _ => (p.text3, false),
    };
    final style = CloudyType.note.copyWith(color: ink);
    return Row(
      spacing: CloudySpace.line,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CloudySpace.line,
              children: [
                if (sign)
                  SizedBox(
                    height:
                        MediaQuery.textScalerOf(context)
                            .scale(style.fontSize!) *
                        style.height!,
                    child: Center(
                      child: IconTheme(
                        data: IconThemeData(color: ink, size: 14),
                        child: const CloudyIcon(CloudyIcons.warning),
                      ),
                    ),
                  ),
                Expanded(child: Text(words, style: style)),
              ],
            ),
          ),
        ),
        if (action case final action?)
          CloudyPressable(
            onPressed: onAction,
            semanticLabel: action,
            // Its own height, so a finger on it lands on neither the arrow
            // under it nor the page.
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CloudyControls.button,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CloudySpace.inset,
                  vertical: CloudySpace.cut,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    action,
                    style: CloudyType.group.copyWith(color: p.accentText),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The typing box: words, files, tools, a voice, and the one button that sends
/// or stops.
///
/// At rest it is one slim row. With the keyboard the words go on top and a
/// second row opens under them. A box without [tools] has nothing for that row
/// and stays slim: it grows by its lines and its files alone, and opens only
/// for a voice. Whatever comes, its lower edge stands still and it grows at its
/// top, so nothing under a thumb moves.
///
/// ```dart
/// CloudyScreen(
///   body: (context, padding) => Messages(padding: padding),
///   foot: CloudyComposer(
///     controller: box,
///     hint: 'Message',
///     leading: AttachButton(),
///     tools: [
///       CloudyComposerTool(
///         label: model.name,
///         mark: ModelMark(model),
///         atRest: true,
///         onPressed: () => box.showShelf(buildModels, id: 'models'),
///       ),
///     ],
///     onSend: send,
///   ),
/// )
/// ```
///
/// It knows no chat: it stands as well under a list, where it starts something
/// new. Everything it shows comes from outside, but the words, which its
/// [controller] keeps.
class CloudyComposer extends StatefulWidget {
  /// The box of [controller].
  const CloudyComposer({
    required this.controller,
    required this.onSend,
    super.key,
    this.hint,
    this.leading,
    this.tools = const [],
    this.trailing,
    this.attachments = const [],
    this.line,
    this.onStop,
    this.sending = false,
    this.stopping = false,
    this.share,
    this.locked,
    this.dictation,
    this.submitOn = CloudySubmitOn.enter,
    this.textCapitalization = TextCapitalization.sentences,
    this.semanticLabel,
    this.id,
    this.dimsPage = false,
    this.words = const CloudyComposerWords(),
  });

  /// The draft, the focus and the list.
  final CloudyComposerController controller;

  /// Sends what is in the box: called while there are words or [attachments],
  /// by the button and by the key [submitOn] names. Null while sending is not
  /// possible; [line] then says why.
  final VoidCallback? onSend;

  /// What stands in the empty box: 'Message', 'Queue a message'.
  final String? hint;

  /// The button at the start, 40 px: a plus.
  final Widget? leading;

  /// The tools after [leading]. With none the box stays one slim row while
  /// somebody writes in it.
  final List<CloudyComposerTool> tools;

  /// The button before the arrow, 40 px: a microphone.
  final Widget? trailing;

  /// The files, each a keyed `CloudyAttachmentTile`: a row over the words, and
  /// a pile while a box with [tools] is closed. One that is new opens the box
  /// and grows into its place, one that is gone shrinks out of it, and the box
  /// stays open. Wrapped in a [CloudyFlightPlace] each one flies into its place
  /// on the message.
  final List<Widget> attachments;

  /// One line on top that says what is wrong: a [CloudyComposerLine].
  final Widget? line;

  /// Stops what runs; null while nothing does. With words in the box the
  /// square stands beside the arrow.
  final VoidCallback? onStop;

  /// Whether a message waits for its answer and the next one has to wait too.
  final bool sending;

  /// Whether a stop waits for its answer.
  final bool stopping;

  /// How much of what the message waits for is there, 0 to 1: a rim fills
  /// round the arrow. Null while it waits for nothing.
  final double? share;

  /// One sentence in place of the box, which cannot be used: 'This phone can
  /// only read.' The draft stays.
  final String? locked;

  /// What the box shows while somebody speaks. Its own buttons become the
  /// dictation's where they stand: [leading] the cross, [trailing] the check,
  /// and the arrow sends the words. [onStop] stays where it is. The draft stays
  /// as it was. A letter typed meanwhile ends it as its check does, and is
  /// kept.
  final CloudyDictation? dictation;

  /// Which Enter of a hardware keyboard sends.
  final CloudySubmitOn submitOn;

  /// When the keyboard turns on capitals.
  final TextCapitalization textCapitalization;

  /// What a screen reader calls the field; null is [hint].
  final String? semanticLabel;

  /// See [CloudyPressable.id]: a page opened `from` it grows out of the whole
  /// box and closes back into it.
  final Object? id;

  /// Whether the page steps back while the box is open, for one that starts
  /// something new under a list: what is written has nothing to do with the
  /// rows behind it. A tap on the page then closes the box and opens no row,
  /// and a finger that scrolls it closes the box as it does. The tabs of a
  /// `CloudyFoot` it stands in stay as bright as the box, and a tap on one
  /// closes the box and opens the tab.
  final bool dimsPage;

  /// The words it says by itself.
  final CloudyComposerWords words;

  @override
  State<CloudyComposer> createState() => _CloudyComposerState();
}

class _CloudyComposerState extends State<CloudyComposer>
    with TickerProviderStateMixin, WidgetsBindingObserver
    implements CloudyComposerHost, CloudyOpener {
  final GlobalKey _boxKey = GlobalKey(debugLabel: 'CloudyComposer box');
  final GlobalKey _fieldKey = GlobalKey(debugLabel: 'CloudyComposer field');
  final GlobalKey _filesKey = GlobalKey(debugLabel: 'CloudyComposer files');
  final LayerLink _link = LayerLink();
  final OverlayPortalController _portal = OverlayPortalController();
  final FocusScopeNode _shelfScope = FocusScopeNode(
    debugLabel: 'CloudyComposer list',
  );

  late final CloudyBoxPose _pose = CloudyBoxPose(
    this,
    open: _unfolds,
    used: _opens,
    slim: _slim,
    voice: widget.dictation != null,
    locked: widget.locked != null,
  );

  late final ValueNotifier<bool> _hasWords = ValueNotifier(_box.hasWords);

  CloudyComposerController get _box => widget.controller;

  // With the focus alone it is still the one row: the keyboard unfolds it.
  late final CloudyKeyboardWatch _keyboard = CloudyKeyboardWatch(
    focused: _box.focus.hasFocus,
  )..addListener(_heard);

  bool get _opens => widget.locked == null && (_keyboard.opens || _held);

  // With no tools there is nothing for a second row: the words stay beside the
  // buttons. Only a voice needs both, its line between them and its words.
  bool get _slim => widget.tools.isEmpty;
  bool get _unfolds => _opens && (!_slim || widget.dictation != null);

  // Whether something else than the writing keeps it open.
  bool get _held =>
      (_box.open && !_box.focus.hasFocus) ||
      widget.dictation != null ||
      _shelfScope.hasFocus;

  RenderCloudyBox? get _render =>
      _boxKey.currentContext?.findRenderObject() as RenderCloudyBox?;

  @override
  void initState() {
    super.initState();
    _joinBox(_box);
    _shelfScope.addListener(_heard);
    _pose.voiceSeen.addListener(_sweep);
    _pose.lockedSeen.addListener(_sweep);
    _pose.shelf.addListener(_sweepShelf);
    _pose.shelfSeen.addListener(_sweepShelf);
    _pose.used.addListener(_sweepShelf);
    WidgetsBinding.instance.addObserver(this);
    if (widget.id != null) CloudyOpener.join(this);
  }

  void _joinBox(CloudyComposerController box) {
    box
      ..join(this)
      ..addListener(_heard);
    _written = box.text.text;
    box.text.addListener(_worded);
  }

  void _leaveBox(CloudyComposerController box) {
    box
      ..leave(this)
      ..removeListener(_heard);
    box.text.removeListener(_worded);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final view = View.of(context);
    _keyboard.begin(view.viewInsets.bottom, view.physicalSize);
    _routes = null;
    _back.sync();
    final fold = CloudyFootScope.of(context)?.fold;
    if (fold == _fold) return;
    _leaveFold();
    _fold = fold?..shut.addListener(_foldTurns);
    _hold();
  }

  // The fold of the foot it stands in. The box holds it open while there is
  // more to it than its hint, or somebody has it in use; the foot sees by
  // itself whether it is higher than one row.
  CloudyFootFold? _fold;

  bool get _folded => _fold?.shut.value ?? false;

  void _foldTurns() => setState(() {});

  void _leaveFold() => _fold
    ?..shut.removeListener(_foldTurns)
    ..hold(this, on: false);

  void _hold() => _fold?.hold(
    this,
    on:
        _box.open ||
        _box.shelf != null ||
        _box.text.text.isNotEmpty ||
        occupied ||
        widget.sending ||
        widget.stopping ||
        widget.onStop != null ||
        widget.locked != null,
  );

  @override
  void didUpdateWidget(CloudyComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _leaveBox(oldWidget.controller);
      _joinBox(widget.controller);
      _hasWords.value = _box.hasWords;
      // The list of the other one folds away; what listens to the glides may
      // not build now.
      SchedulerBinding.instance.addPostFrameCallback((_) => _heard());
    }
    if (oldWidget.id != widget.id) {
      CloudyOpener.leave(this);
      if (widget.id != null) CloudyOpener.join(this);
    }
    if (widget.locked != null && oldWidget.locked == null) {
      // The focus and the list tell their listeners, which may not happen in
      // the middle of a build.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.locked != null) _box.close();
      });
    }
    _openForFiles(oldWidget.attachments);
    final was = oldWidget.dictation;
    if (widget.dictation case final now?) {
      if (was == null || CloudyDictationHand.isAnew(was.state, now.state)) {
        _pressed = null;
      }
    }
    _go();
  }

  // A file that is new opens the box: it shows its name, its size and its
  // cross, which a pile does not. One taken out leaves the box as it is.
  void _openForFiles(List<Widget> before) {
    final now = widget.attachments;
    if (identical(before, now)) return;
    final had = {for (final file in before) file.key};
    if (now.every((file) => had.contains(file.key))) return;
    // The box tells its listeners, which may not happen in a build.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.locked != null) return;
      if (widget.attachments.isNotEmpty) _box.expand();
    });
  }

  @override
  void activate() {
    super.activate();
    if (widget.id != null) CloudyOpener.join(this);
  }

  @override
  void deactivate() {
    CloudyOpener.leave(this);
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_escape);
    _back.release();
    _leaveFold();
    _leaveBox(_box);
    _shelfScope
      ..removeListener(_heard)
      ..dispose();
    _hintBack.dispose();
    _lineBack.dispose();
    _keyboard.dispose();
    _pose.dispose();
    _hasWords.dispose();
    super.dispose();
  }

  // Sends every number where the state wants it; one that is on its way there
  // goes on.
  void _go() {
    void send(
      CloudyGlide place,
      CloudyGlide seen, {
      required bool on,
      bool moves = false,
    }) {
      final to = on ? 1.0 : 0.0;
      if (place.goal != to) place.go(context, to);
      if (seen.goal != to) seen.go(context, to, moves: moves);
    }

    _hold();
    _unfold();
    _dim();
    send(_pose.voice, _pose.voiceSeen, on: _speaks);
    send(_pose.locked, _pose.lockedSeen, on: widget.locked != null);
  }

  void _unfold() {
    final opens = _pose.opens = _unfolds;
    final uses = _pose.uses = _opens;
    _pose.way.go(context, open: opens);
    // Closing with nothing travelling, the words stand among the tools at once:
    // those go with it.
    _pose.seen.go(context, open: opens, moves: !opens);
    _pose.used.go(context, open: uses, moves: !uses);
    final slim = _slim ? 1.0 : 0.0;
    if (_pose.slim.goal != slim) _pose.slim.go(context, slim);
  }

  // What still shows while it leaves, and the button that ended it.
  CloudyDictation? _dictation;
  CloudyDictationPress? _pressed;
  String? _locked;

  // Whether the row is the voice's. Words that stay in the box have it back
  // while they grow firm.
  bool get _speaks => switch (widget.dictation) {
    null => false,
    final said =>
      said.state != CloudyDictationState.settled ||
          CloudyDictationHand.endingOf(said, _pressed) ==
              CloudyDictationPress.send,
  };

  bool get _saidAll =>
      _dictation != null &&
      widget.dictation == null &&
      _pose.voiceSeen.goal == 0 &&
      !_pose.voiceSeen.moving;

  void _sweep() {
    final locked = _pose.lockedSeen;
    final shut = _locked != null && locked.goal == 0 && !locked.moving;
    if (!_saidAll && !shut) return;
    setState(() {
      if (_saidAll) _dictation = null;
      if (shut) _locked = null;
    });
  }

  // A caret that moves in a draft is told as its words are, and types nothing.
  String _written = '';

  void _worded() {
    _hasWords.value = _box.hasWords;
    final now = _box.text.text;
    if (now.isNotEmpty && now != _written) _keyboard.typed();
    _written = now;
    _hold();
  }

  void _heard() {
    if (!mounted) return;
    _keyboard.focus(has: _box.focus.hasFocus, open: _pose.uses);
    _shelve();
    setState(_go);
  }

  // The list.
  WidgetBuilder? _shelf;
  Object? _shelfId;
  double _room = 0;
  double _width = 0;
  double? _fling;
  FocusNode? _cameFrom;

  late final CloudyPanelBack _back = CloudyPanelBack(() => _box.closeShelf());

  void _shelve() {
    final shelf = _box.shelf;
    if (shelf != null) {
      final comes = _pose.shelfSeen.goal == 0;
      _shelf = shelf;
      _shelfId = _box.shelfId;
      if (!comes) return;
      _measure();
      _portal.show();
      _back.hold(context);
      HardwareKeyboard.instance.addHandler(_escape);
      // First that it is seen: that is what says the list is wanted.
      _pose.shelfSeen.go(context, 1, moves: false);
      _pose.shelf.go(context, 1);
      // Opened by a key it takes the keys; a finger leaves them to the words.
      if (!cloudyKeyFiring) return;
      _cameFrom = FocusManager.instance.primaryFocus;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _box.shelf != null) _shelfScope.nextFocus();
      });
    } else if (_pose.shelfSeen.goal != 0) {
      _back.release();
      HardwareKeyboard.instance.removeHandler(_escape);
      // Where nothing travels it fades in its place, and is gone after that.
      if (!cloudyReduceMotion(context)) {
        _pose.shelf.go(context, 0, speed: _fling);
      }
      _pose.shelfSeen.go(context, 0, moves: false);
      if (_shelfScope.hasFocus) _cameFrom?.requestFocus();
      _cameFrom = null;
    }
  }

  void _sweepShelf() {
    final (place, seen) = (_pose.shelf, _pose.shelfSeen);
    if (!_portal.isShowing || seen.goal != 0 || seen.moving) return;
    // It has faded where it stood.
    if (place.goal != 0) return place.hold(0);
    if (place.moving || place.value != 0) return;
    // The glide is still telling its listeners, inside a frame's ticks.
    if (_shelf != null) setState(() => _shelf = null);
    if (widget.dimsPage && (_pose.uses || _pose.used.value != 0)) return;
    _portal.hide();
  }

  // How much of the page's own tone lies over it.
  static const double _veil = 0.62;

  // The veil lies where the list does, and is there from the first frame of the
  // way open.
  void _dim() {
    if (!widget.dimsPage || !_opens || _portal.isShowing) return;
    cloudyOutOfBuild(() {
      if (mounted && widget.dimsPage && _opens) _portal.show();
    });
  }

  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _box.shelf == null) {
      return false;
    }
    _box.closeShelf();
    return true;
  }

  // A tool that picks opens its own list, which is built anew with the box: a
  // pick shows in both in one frame.
  CloudyComposerTool _ready(CloudyComposerTool tool) {
    if (tool is! CloudyComposerPick) return tool;
    final id = tool.id;
    void close() {
      if (_box.shelfId == id) _box.closeShelf();
    }

    return tool.button(
      expanded: _box.shelfId == id,
      open: () => _box.showShelf(id: id, (_) {
        final now = widget.tools
            .whereType<CloudyComposerPick<Object?>>()
            .where((pick) => pick.id == id)
            .firstOrNull;
        return (now ?? tool).list(onSeen: close);
      }),
    );
  }

  // Let go fast it goes on with the finger; slowly, to the nearer side.
  void _letGo(double speed) {
    const fast = 1.5;
    final shuts = speed < -fast || (speed < fast && _pose.shelf.value < 0.6);
    if (!shuts) return _pose.shelf.go(context, 1, speed: speed);
    _fling = speed;
    _box.closeShelf();
    _fling = null;
  }

  void _measure() {
    final render = _render;
    if (render == null || !render.attached || !render.hasSize) return;
    final view = MediaQueryData.fromView(View.of(context));
    // Out of a folded box it grows as that unfolds, for the open one.
    final part = CloudyFootPlace.partOf(context);
    final folds = part != null && part.folded > 0;
    final top = folds
        ? view.size.height - _fold!.rest
        : render.localToGlobal(Offset.zero).dy;
    final safe = view.padding.top;
    // The page's head stays in sight over the longest list.
    _room = math.max(
      math.min(top, CloudyControls.row * 3),
      top - safe - CloudyControls.head,
    );
    _width = render.wide;
  }

  // Android closes the keyboard on a back and leaves the field its focus, which
  // goes with it here.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final view = View.of(context);
    final left = _keyboard.stands(view.viewInsets.bottom, view.physicalSize);
    if (left) _box.focus.unfocus();
    if (_shelf == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shelf == null) return;
      final (room, width) = (_room, _width);
      _measure();
      if (room != _room || width != _width) setState(() {});
    });
  }

  // The flight.
  late Object _wordsId = Object();

  @override
  bool get occupied =>
      widget.attachments.isNotEmpty || widget.dictation != null;

  static T? _find<T extends RenderObject>(RenderObject? node) {
    if (node == null || node is T) return node as T?;
    T? found;
    node.visitChildren((child) => found ??= _find<T>(child));
    return found;
  }

  // How far the hint is back after words have left. It waits until the box is
  // all but closed: on its way there it would run over the tools.
  late final CloudyGlide _hintBack = CloudyGlide(vsync: this, value: 1);

  @override
  void leaving(Object id, String words) {
    final air = CloudyFlightState.around(context);
    if (air == null) return;
    final field = _find<RenderEditable>(
      _fieldKey.currentContext?.findRenderObject(),
    );
    if (words.isNotEmpty && field != null && field.hasSize) {
      void hint() {
        if (!mounted) return;
        _hintBack
          ..hold(0)
          ..go(context, 1, spring: CloudyMotion.page, moves: false);
      }

      hint();
      final start = MatrixUtils.transformRect(
        field.getTransformTo(null),
        Offset.zero & field.size,
      );
      // The room RenderEditable keeps for its caret is none of the lines'.
      final wide = field.size.width - field.cursorWidth - 1;
      final whole = start.translate(0, -field.offset.pixels);
      final render = _render!;
      final shown = MatrixUtils.transformRect(
        render.getTransformTo(null),
        render.wordsShown,
      );
      air.leave(
        id,
        // Without that room, or words that begin at the right would start off
        // their line.
        whole.topLeft & Size(wide, whole.height),
        words: words,
        bare: TextPainter(
          text: field.text,
          textDirection: field.textDirection,
          textScaler: field.textScaler,
          strutStyle: field.strutStyle,
        )..layout(minWidth: wide, maxWidth: wide),
        window: start.intersect(shown).shift(-whole.topLeft),
        ground: fill,
        box: render,
        onWaits: hint,
      );
    }
    air.leavePlaces(_filesKey.currentContext?.findRenderObject(), box: _render);
  }

  @override
  void returning(Object id, String words) {
    // In one row few of them would show; a file that comes opens it as well.
    if (words.isNotEmpty) _box.expand();
    final air = CloudyFlightState.around(context);
    final field = _fieldKey.currentContext?.findRenderObject();
    if (air == null || field is! RenderCloudyFlightPlace) return;
    if (!air.goBack(id, words, into: field, ground: fill, typing: _render)) {
      return;
    }
    _lineBack
      ..hold(0)
      ..go(context, 1, spring: CloudyMotion.follows, moves: false);
    if (words.isNotEmpty) setState(() => _wordsId = id);
  }

  // How far the line on top is there after a message came back, which has to
  // get past it.
  late final CloudyGlide _lineBack = CloudyGlide(vsync: this, value: 1);

  // The whole box as what a page grows out of.
  List<ModalRoute<Object?>>? _routes;

  @override
  Object? get id => widget.id;

  @override
  List<ModalRoute<Object?>> get routes =>
      _routes ??= CloudyOpener.routesAround(context);

  @override
  RenderBox? get box => _render;

  @override
  Rect get look => Offset.zero & _render!.size;

  @override
  Color get fill => CloudyTokens.of(context).palette.surface1;

  @override
  BorderRadius get corners {
    final look = this.look;
    final whole = _block?.outlineFrom(_render!).outerRect ?? look;
    return cloudyCutCorners(
      CloudyRadii.allBlock,
      top: look.top - whole.top,
      bottom: whole.bottom - look.bottom,
    );
  }

  // The foot's block, when the box is a part of one: the two are one shape.
  CloudyFootBlock? _block;

  @override
  final Map<Object, RenderCloudyHero> heroes = {};

  @override
  void paintContent(PaintingContext context, Offset offset) =>
      _render?.paintContent(context, offset);

  @override
  void awayChanged() => _render?.markNeedsPaint();

  // A page that is closing back into the box is not opened again by a tap: it
  // stands for what was sent, and the box holds something else by now.
  @override
  void press() {}

  void _send() {
    if (!_box.hasWords && widget.attachments.isEmpty) return;
    // Spoken words that still grow firm are in the box already.
    if (widget.dictation case final said? when !_speaks) said.onKeep();
    widget.onSend?.call();
  }

  // Typing ends a dictation, and the letter typed is kept with the words.
  void _typed(String _) {
    if (widget.dictation case CloudyDictation(:final state, :final onKeep)
        when state != CloudyDictationState.checking) {
      setState(() => _pressed = CloudyDictationPress.keep);
      onKeep();
    }
  }

  // Gone before the sentence that takes the place of the box comes.
  Widget _usual(Widget child) => CloudyFadeBy(
    glide: _pose.lockedSeen,
    leaving: true,
    over: const (0, 0.4),
    child: child,
  );

  // [child], or while [out] only its picture: another one has its place.
  static Widget _off(Widget child, {required bool out}) => IgnorePointer(
    ignoring: out,
    child: ExcludeSemantics(
      excluding: out,
      child: ExcludeFocus(excluding: out, child: child),
    ),
  );

  // The draft a dictation found: its own words join it as it goes, and are not
  // to be read twice.
  String _before = '';

  // What the buttons do for the voice, or did until it left.
  CloudyDictationHand? get _hand => switch (_dictation) {
    final dictation? => CloudyDictationHand(
      dictation,
      pressed: _pressed,
      drafted:
          widget.attachments.isNotEmpty ||
          '${dictation.before ?? _before}${dictation.after}'.trim().isNotEmpty,
      onPress: (by) => setState(() => _pressed = by),
    ),
    null => null,
  };

  // The one arrow, for what is written and for what is said.
  Widget _arrow(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _hasWords,
    builder: (context, hasWords, _) {
      final said = _speaks ? widget.dictation : null;
      final hand = said == null ? null : _hand;
      final writes = hasWords || widget.attachments.isNotEmpty;
      final send = hand == null
          ? (writes && widget.onSend != null ? _send : null)
          : said!.onSend != null && (hand.sendable || writes)
          // Not to be pressed now, it still looks as it will be.
          ? hand.press(context, CloudyDictationPress.send) ?? () {}
          : null;
      return CloudySendButton(
        onSend: send,
        onEmpty: hand == null ? _box.focus.requestFocus : null,
        onStop: widget.onStop,
        sending:
            widget.sending || (hand?.busy(CloudyDictationPress.send) ?? false),
        stopping: widget.stopping,
        sendLabel: said == null ? widget.words.send : said.words.send,
        stopLabel: widget.words.stop,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final slot = CloudySlot.maybeOf(context, draws: true);
    _block = CloudyFootPlace.blockAt(context);
    // A slim box shows all it holds, whether somebody writes in it or not.
    final open = _opens || _slim;
    if (widget.dictation case final dictation?) _dictation = dictation;
    if (widget.locked case final locked?) _locked = locked;
    if (_saidAll) _dictation = null;
    final here = widget.dictation != null;
    final speaks = _speaks;
    if (here) _before = _box.text.text;
    final hand = _hand;
    final CloudyComposer(:line, :leading, :trailing) = widget;
    final tools = [for (final tool in widget.tools) _ready(tool)];
    final seats = <CloudyBoxSeat, Widget>{
      CloudyBoxSeat.line: CloudySwap(
        room: CloudySwapRoom.glides,
        inTurn: true,
        child: line == null
            ? null
            : Padding(
                key: line.key == null
                    ? line is CloudyComposerLine
                          ? ValueKey<(CloudyTone, String)>((
                              line.tone,
                              line.words,
                            ))
                          : null
                    : ValueKey<Key>(line.key!),
                padding: EdgeInsetsDirectional.fromSTEB(
                  CloudySpace.inset,
                  CloudySpace.between,
                  // The word of an action brings room of its own.
                  line is CloudyComposerLine && line.action != null
                      ? CloudySpace.nested
                      : CloudySpace.inset,
                  0,
                ),
                child: CloudyFade(
                  on: _lineBack,
                  shows: () => (_lineBack.value - 0.9) / 0.1,
                  child: line,
                ),
              ),
      ),
      CloudyBoxSeat.files: KeyedSubtree(
        key: _filesKey,
        child: _usual(
          CloudyTray(
            open: open,
            ground: p.surface1,
            children: widget.attachments,
          ),
        ),
      ),
      if (widget.hint case final hint?)
        CloudyBoxSeat.hint: _usual(
          CloudyFadeBy(
            glide: _hintBack,
            over: const (0.75, 1),
            child: _hint(p, hint),
          ),
        ),
      CloudyBoxSeat.field: _usual(
        IgnorePointer(
          ignoring: here,
          child: ExcludeSemantics(
            excluding: here,
            child: Opacity(
              // The dictation shows the draft in the same place.
              opacity: here ? 0 : 1,
              child: CloudyFlightPlace(
                key: _fieldKey,
                id: _wordsId,
                child: CloudyInput(
                  controller: _box.text,
                  focusNode: _box.focus,
                  place: CloudyInputPlace.none,
                  variant: CloudyInputVariant.multiline,
                  minLines: 1,
                  // All its lines from the focus on, so that a long draft does
                  // not scroll to its cursor before the box has room for it.
                  maxLines: open || _box.open ? RenderCloudyBox.mostLines : 1,
                  // PLACEHOLDER(copy)
                  semanticLabel:
                      widget.semanticLabel ??
                      ((widget.hint?.trim().isNotEmpty ?? false)
                          ? widget.hint
                          : 'Message'),
                  submitOn: widget.submitOn,
                  textCapitalization: widget.textCapitalization,
                  onChanged: _typed,
                  onSubmitted: (_) => _send(),
                ),
              ),
            ),
          ),
        ),
      ),
      if (leading != null || hand != null)
        CloudyBoxSeat.leading: _usual(
          CloudyBecomes(
            turn: _pose.voiceSeen,
            now: leading == null ? null : _off(leading, out: speaks || _folded),
            next: hand == null
                ? null
                : (way) =>
                      _off(CloudyDictationCross(hand, way: way), out: !speaks),
          ),
        ),
      CloudyBoxSeat.tools: CloudyTools(
        pose: _pose,
        tools: tools,
        wrap: (tool) => _usual(_off(tool, out: _folded)),
      ),
      CloudyBoxSeat.trailing: _usual(
        CloudyBecomes(
          turn: _pose.voiceSeen,
          now: _off(
            out: speaks,
            CloudySwap(
              inTurn: true,
              alignment: AlignmentDirectional.centerEnd,
              child: trailing == null
                  ? null
                  : KeyedSubtree(
                      key: ValueKey<(Type, Key?)>((
                        trailing.runtimeType,
                        trailing.key,
                      )),
                      child: trailing,
                    ),
            ),
          ),
          next: hand == null
              ? null
              : (way) => _off(
                  CloudyDictationTile.keep(hand, way: way),
                  out: !speaks,
                ),
        ),
      ),
      CloudyBoxSeat.send: _usual(
        Stack(
          children: [
            _arrow(context),
            PositionedDirectional(
              end: 0,
              top: 0,
              width: CloudyControls.button,
              height: CloudyControls.button,
              child: IgnorePointer(
                child: CloudyRim(
                  share: widget.share,
                  line: p.accent,
                  track: p.surface3,
                  corners: CloudyRadii.allNested,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
      if (_dictation case final dictation?)
        CloudyBoxSeat.dictation: _usual(
          _off(
            out: !here,
            ListenableBuilder(
              listenable: _box.text,
              builder: (context, child) {
                if (widget.dictation != null) _before = _box.text.text;
                return CloudyDictationScope(
                  before: _before,
                  pressed: _pressed,
                  leaves: !here,
                  child: child!,
                );
              },
              child: dictation,
            ),
          ),
        ),
      if (hand != null)
        CloudyBoxSeat.voice: _usual(
          CloudyDictationLine(hand, turn: _pose.voiceSeen),
        ),
      if (_locked case final locked?)
        CloudyBoxSeat.locked: CloudyFadeBy(
          glide: _pose.lockedSeen,
          over: const (0.4, 1),
          child: _Locked(locked),
        ),
    };
    const style = CloudyType.reading;
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _list,
      child: CompositedTransformTarget(
        link: _link,
        child: _back.inside(
          TextFieldTapRegion(
            child: CloudyGround(
              tone: CloudyTone.plain,
              child: CloudyToastClearance(
                corners: CloudyRadii.allBlock,
                moves: true,
                child: CloudyBox(
                  key: _boxKey,
                  pose: _pose,
                  ground: p.surface1,
                  corners: _block?.drawsGround ?? false
                      ? null
                      : slot == null
                      ? CloudyRadii.allBlock
                      : BorderRadius.vertical(
                          top: slot.first
                              ? CloudyRadii.allBlock.topLeft
                              : Radius.zero,
                          bottom: slot.last
                              ? CloudyRadii.allBlock.bottomLeft
                              : Radius.zero,
                        ),
                  lineHeight: CloudyTextLine.of(context, style).height,
                  direction: Directionality.of(context),
                  opener: widget.id == null ? null : this,
                  part: CloudyFootPlace.partOf(context),
                  seats: seats,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Drawn here and not by the field, because it can become another one and goes
  // before the words do. While somebody speaks it steps aside for their caret.
  Widget _hint(CloudyPalette p, String hint) {
    final said = widget.dictation;
    final says = said?.words.speak ?? hint;
    return Semantics(
      // Said once it does listen.
      liveRegion: said?.state == CloudyDictationState.listening,
      child: ExcludeSemantics(
        excluding: says == (widget.semanticLabel ?? hint),
        child: CloudyFieldHint(
          controller: _box.text,
          focusNode: _box.focus,
          caret: said == null,
          child: CloudySpeakHint(
            here:
                said == null ||
                (said.heard.trim().isEmpty &&
                    CloudyDictationHand.isOpen(said.state)),
            child: ValueListenableBuilder<double>(
              valueListenable: _pose.voice,
              builder: (context, voice, child) => Transform.translate(
                offset: Offset(
                  Directionality.of(context) == TextDirection.ltr
                      ? CloudySpace.between * voice
                      : -CloudySpace.between * voice,
                  0,
                ),
                child: child,
              ),
              child: CloudyWords(
                // One takes the other's place at once: the place never empties.
                key: ValueKey<bool>(said == null),
                says,
                vsync: this,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.reading.copyWith(color: p.textDisabled),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final shelf = _shelf;
    final render = _render;
    if (render == null) return const SizedBox.shrink();
    final p = CloudyTokens.of(context).palette;
    // Both wrappers lie outside the follower: under it a finger beside the list
    // lands outside their bounds. The field keeps its focus and its keyboard
    // under the list and the tap that closes it.
    return TextFieldTapRegion(
      child: _back.inside(
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          child: CloudyShelf(
            pose: _pose,
            box: render,
            block: _block,
            width: _width,
            room: _room,
            palette: p,
            veil: widget.dimsPage ? p.bg.withValues(alpha: _veil) : null,
            still: cloudyReduceMotion(context),
            scope: _shelfScope,
            onClose: _box.closeShelf,
            onBeside: _box.close,
            onFling: _letGo,
            child: shelf == null
                ? null
                : CloudySwap(
                    room: CloudySwapRoom.glides,
                    inTurn: true,
                    child: KeyedSubtree(
                      key: ValueKey<Object?>(_shelfId),
                      child: Builder(builder: shelf),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The sentence in place of the box.
class _Locked extends StatelessWidget {
  const _Locked(this.sentence);

  final String sentence;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CloudyControls.head),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CloudySpace.inset,
          vertical: CloudySpace.between,
        ),
        child: Row(
          spacing: CloudySpace.beside,
          children: [
            const CloudyIcon(
              CloudyIcons.lock,
              size: CloudyIconSize.text,
              tone: CloudyIconTone.quiet,
            ),
            Expanded(
              child: Text(
                sentence,
                style: CloudyType.note.copyWith(color: p.text3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
