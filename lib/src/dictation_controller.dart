// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDictationController: a voice that writes into a typing box, from the
// press on the microphone to the words in the draft. The app opens the
// microphone and understands; this knows what the box shows meanwhile. No word
// is ever lost here: what was heard goes into the draft when the microphone is
// taken away, when the app goes to the back and when the page goes, and what
// was thrown away is offered back.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/composer.dart' show CloudyComposerLine;
import 'package:cloudy_xui/src/composer_controller.dart';
import 'package:cloudy_xui/src/dictation.dart';
import 'package:cloudy_xui/src/download_row.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart' show CloudyIcons;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart' show CloudyTone;
import 'package:cloudy_xui/src/voice_line.dart' show cloudySilence;
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/widgets.dart';

/// What came of asking for the microphone.
enum CloudyMicrophone {
  /// It listens.
  open,

  /// The person, or the phone, does not allow it.
  refused,

  /// Another app holds it.
  taken,
}

/// A voice that writes into a typing box.
///
/// The app gives it its recogniser as three calls, and tells it the words and
/// how loud they are as they come. Everything a person sees and everything that
/// can go wrong on the way is the box's: the choice of a voice model, the
/// permission, the words as they come, the check, an undo, a call that
/// interrupts.
///
/// ```dart
/// late final voice = CloudyDictationController(
///   box: box,
///   onListen: recogniser.open, // calls voice.hear, sets voice.level.value
///   onFinish: recogniser.finish, // the careful reading
///   onCancel: recogniser.close,
/// );
///
/// ListenableBuilder(
///   listenable: voice,
///   builder: (context, _) => CloudyComposer(
///     controller: box,
///     trailing: CloudyMicrophoneButton(voice),
///     line: voice.line,
///     dictation: voice.view(onSend: send),
///     onSend: send,
///   ),
/// )
/// ```
///
/// The typing box stands under a `CloudyToastStack`, which offers back what was
/// thrown away. Whoever makes a controller disposes it, before the [box].
class CloudyDictationController extends ChangeNotifier
    with WidgetsBindingObserver {
  /// A voice for [box].
  CloudyDictationController({
    required this.box,
    required this.onListen,
    required this.onFinish,
    required this.onCancel,
    this.onAllow,
    this.words = const CloudyDictationWords(),
    this.restsAfter = const Duration(minutes: 1),
  }) {
    WidgetsBinding.instance.addObserver(this);
    level.addListener(_sounds);
    box.text.addListener(_goesOn);
  }

  /// The typing box it writes into.
  final CloudyComposerController box;

  /// Opens the microphone, asking for the permission where that is needed. From
  /// then on the app calls [hear] and sets [level]. What it throws is reported
  /// and shown as a microphone that did not start.
  final Future<CloudyMicrophone> Function() onListen;

  /// Closes the microphone and gives the careful reading of all that was said;
  /// null, blank or an error keeps what was heard last.
  final Future<String?> Function() onFinish;

  /// Closes the microphone; what was said is not wanted. The next [onListen]
  /// waits for it.
  final Future<void> Function() onCancel;

  /// Runs on a press of 'Allow' before [onListen] is tried again: opens the
  /// phone's settings, where a refusal is for good. Null just tries again.
  final Future<void> Function()? onAllow;

  /// Everything it says.
  final CloudyDictationWords words;

  /// After this long without a sound it stops by itself and keeps the words;
  /// null never does.
  final Duration? restsAfter;

  /// How loud the voice is now, 0 for a quiet room to 1: set it as often as the
  /// recogniser says.
  final ValueNotifier<double> level = ValueNotifier(0);

  // ---- how far it is ----

  /// How far it is; null while nobody speaks.
  CloudyDictationState? get state => _state;
  CloudyDictationState? _state;

  /// What was understood so far.
  String get heard => _heard;
  String _heard = '';

  CloudyDictationEnd? _ending;

  // Every press that begins or ends a dictation is a turn of its own: an answer
  // to an older one finds that it is over.
  int _turn = 0;
  bool _disposed = false;

  // The microphone on its way open, and on its way shut.
  Future<void> _opening = Future.value();
  Future<void> _closing = Future.value();

  // Whether anything was loud enough to be a word.
  bool _sounded = false;

  bool get _listens =>
      _state == CloudyDictationState.starting ||
      _state == CloudyDictationState.listening;

  void _tell() {
    _whyOver = _state == null && _why != null ? box.text.text : null;
    if (!_disposed) notifyListeners();
  }

  /// What a press on the microphone does: it listens, or shows the [models]
  /// first when none is on the phone yet. Shown already, they go again.
  void press() {
    // The words before are in the box: only how they grow firm is cut short.
    if (_state == CloudyDictationState.settled) _land();
    if (_state != null) return;
    if (_models.isEmpty || _ready(_models)) return start();
    if (box.shelfId != this) _why = null;
    box.showShelf((_) => _Models(this), id: this);
    _tell();
  }

  /// Listens. While it does this does nothing.
  void start() => unawaited(_start());

  Future<void> _start() async {
    if (_state != null || _disposed || _asking) return;
    final turn = ++_turn;
    if (box.shelfId == this) box.closeShelf();
    // A microphone that was refused the last time may be so again: the box
    // stays shut until the answer is there.
    final refused = _refused;
    _asking = refused;
    _heard = '';
    _ending = null;
    _note = null;
    _sounded = false;
    level.value = 0;
    if (!refused) {
      _why = null;
      _state = CloudyDictationState.starting;
      box.text.addListener(_tell);
      _tell();
    }
    await _closing;
    if (turn != _turn) return;
    CloudyMicrophone? answer;
    final opening = _opening = _run('opening the microphone', () async {
      answer = await onListen();
    });
    await opening;
    _asking = false;
    // Meanwhile it was thrown away, and is being closed.
    if (turn != _turn) return;
    _refused = answer == CloudyMicrophone.refused;
    if (answer != CloudyMicrophone.open) {
      _why = switch (answer) {
        CloudyMicrophone.refused => _Why.refused,
        CloudyMicrophone.taken => _Why.taken,
        _ => _Why.broken,
      };
      return _shut();
    }
    if (refused) {
      _why = null;
      box.text.addListener(_tell);
    }
    _state = CloudyDictationState.listening;
    _tell();
    _listen();
  }

  bool _asking = false;
  bool _refused = false;

  // An error of the app's is reported and never lost, and stops nothing here.
  static Future<void> _run(String what, Future<void> Function() call) async {
    try {
      await call();
      // Whatever the app's recogniser throws has to leave the words alone.
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'cloudy_xui',
          context: ErrorDescription('while $what for a dictation'),
        ),
      );
    }
  }

  /// What was understood so far, all of it: earlier words may have changed.
  void hear(String words) {
    if (_state == null || _state == CloudyDictationState.settled) return;
    if (words == _heard) return;
    _heard = words;
    _note = null;
    if (_listens) _listen();
    _tell();
  }

  /// Ends it and keeps the words in the box, once they are checked.
  void keep() => unawaited(_finish(CloudyDictationEnd.keep));

  Future<void> _finish(CloudyDictationEnd ending) async {
    switch (_state) {
      case null:
        return;
      case CloudyDictationState.settled:
        // They stand in the box already.
        return _land();
      case CloudyDictationState.checking:
        _ending = ending;
        return _tell();
      case _:
    }
    // A sound that no word has come of yet may still be one.
    if (_heard.trim().isEmpty && !_sounded) {
      _close();
      _shut();
      // The draft, or files alone.
      if (ending == CloudyDictationEnd.send) _send?.call();
      return;
    }
    final turn = ++_turn;
    _hush();
    _ending = ending;
    _state = CloudyDictationState.checking;
    level.value = 0;
    _tell();
    String? read;
    await _opening;
    await _run('checking the words', () async => read = await onFinish());
    if (turn != _turn) return;
    final careful = read?.trim() ?? '';
    _settle(careful.isEmpty ? _heard.trim() : careful);
  }

  // The draft as it was, and round the words while they settle.
  TextEditingValue _draft = TextEditingValue.empty;
  Timer? _lands;

  // The words are the draft's from here on: what is shown after this is only
  // how they come to stand there.
  void _settle(String careful) {
    if (careful.isEmpty) return _shut();
    _draft = box.text.value;
    _heard = careful;
    _state = CloudyDictationState.settled;
    box.text.removeListener(_tell);
    box.add(careful);
    _tell();
    final settles = cloudySettles(sent: _ending == CloudyDictationEnd.send);
    _lands = Timer(settles * timeDilation, _land);
  }

  void _land() {
    _lands?.cancel();
    final send = _ending == CloudyDictationEnd.send ? _send : null;
    _state = null;
    _turn++;
    if (send == null) {
      // More words than the field shows: it stands where they end, as the
      // dictation over it does.
      box.focus.context
          ?.findAncestorStateOfType<EditableTextState>()
          ?.bringIntoView(box.text.selection.extent);
      box.expand();
    }
    _tell();
    send?.call();
  }

  /// Ends it and throws the words away; for some seconds a press brings them
  /// back.
  void drop() {
    if (_state == null) return;
    final gone = _heard.trim();
    final settled = _state == CloudyDictationState.settled;
    if (!settled) _close();
    // They stood in the box for a moment already.
    if (settled) box.text.value = _draft;
    _shut();
    if (gone.isEmpty) return;
    final context = box.focus.context;
    if (context == null) return;
    _offer = CloudyToast.show(
      context,
      title: words.dropped,
      action: CloudyToastAction(
        label: words.undo,
        onPressed: () {
          box.add(gone);
          if (_state == null) box.expand();
        },
      ),
    );
  }

  // Takes down what was offered: with the page goes the box it would act on.
  VoidCallback? _offer;

  /// Another app, a call or the system has taken the microphone away: the words
  /// are kept, and the box offers to go on.
  void interrupt() => _break(_Why.interrupted);

  void _break(_Why why) {
    if (!_listens) return;
    _why = why;
    unawaited(_finish(CloudyDictationEnd.keep));
  }

  // The microphone is opened and shut one after the other, whatever a finger
  // does meanwhile.
  void _close() {
    final opening = _opening;
    _closing = _run('closing the microphone', () async {
      await opening;
      await onCancel();
    });
  }

  void _shut() {
    _turn++;
    _hush();
    _lands?.cancel();
    box.text.removeListener(_tell);
    _state = null;
    level.value = 0;
    _tell();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Nobody sees any more that it listens. While it is starting, the phone may
    // be asking for the permission over the app.
    if (state == AppLifecycleState.hidden &&
        _state == CloudyDictationState.listening) {
      interrupt();
    }
  }

  // ---- what it hears ----

  String? _note;
  double _loudest = 0;
  Timer? _waits;
  Timer? _rests;

  // A voice that is there and gives no word is at most this loud.
  static const double _low = 0.2;
  static const Duration _patience = Duration(seconds: 4);

  void _listen() {
    _loudest = 0;
    _waits?.cancel();
    _waits = Timer(_patience, _wonder);
    _restart();
  }

  void _restart() {
    _rests?.cancel();
    if (restsAfter case final after?) {
      _rests = Timer(after, () => _break(_Why.rested));
    }
  }

  void _hush() {
    _waits?.cancel();
    _rests?.cancel();
    _waits = _rests = null;
    _note = null;
  }

  void _sounds() {
    if (_state != CloudyDictationState.listening) return;
    final loud = level.value;
    if (loud <= cloudySilence) return;
    _sounded = true;
    if (loud > _loudest) _loudest = loud;
    _restart();
    if (_note != null && (loud >= _low || _note == words.silent)) {
      _note = null;
      _tell();
      _loudest = loud;
      _waits?.cancel();
      _waits = Timer(_patience, _wonder);
    }
  }

  // No word has come for a while: says why, as far as that can be told.
  void _wonder() {
    final note = _loudest > cloudySilence
        ? (_loudest < _low ? words.tooQuiet : null)
        : (_heard.isEmpty ? words.silent : null);
    _loudest = 0;
    _waits = Timer(_patience, _wonder);
    if (note == _note || (note == null && _note == words.silent)) return;
    _note = note;
    _tell();
  }

  // ---- the voice models ----

  /// The voice models the phone can have, a row for each; none when dictation
  /// needs no model. While none is ready a press on the microphone shows them.
  /// Set them anew whenever one changes: a model that becomes ready while the
  /// list is open is listened with at once.
  List<CloudyDownloadRow> get models => _models;
  List<CloudyDownloadRow> _models = const [];
  set models(List<CloudyDownloadRow> value) {
    final old = {for (final model in _models) model.name: model.state};
    final had = _models.isNotEmpty && _ready(_models);
    _models = value;
    _tell();
    if (old.isEmpty || _disposed) return;
    final open = box.shelfId == this;
    final context = box.focus.context;
    if (!had && _ready(value)) {
      // The rim is seen full before the list goes.
      if (open) {
        _full = Timer(CloudyMotion.settled * timeDilation, () {
          if (box.shelfId == this) start();
        });
        return;
      }
      if (context == null) return;
      CloudyToast.show(
        context,
        title: words.modelReady,
        variant: CloudyToastVariant.success,
      );
    }
    for (final model in value) {
      if (open || context == null) return;
      if (model.state != CloudyDownloadState.failed) continue;
      if (old[model.name] != CloudyDownloadState.loading) continue;
      CloudyToast.show(
        context,
        title: words.modelFailed,
        variant: CloudyToastVariant.danger,
        action: model.onLoad == null
            ? null
            : CloudyToastAction(label: words.again, onPressed: model.onLoad!),
      );
    }
  }

  Timer? _full;

  static bool _ready(List<CloudyDownloadRow> models) =>
      models.any((model) => model.state == CloudyDownloadState.ready);

  /// The model on its way, while none is there.
  CloudyDownloadRow? get _coming {
    if (_ready(_models)) return null;
    for (final state in const [
      CloudyDownloadState.loading,
      CloudyDownloadState.failed,
      CloudyDownloadState.paused,
    ]) {
      for (final model in _models) {
        if (model.state == state) return model;
      }
    }
    return null;
  }

  // ---- what the box shows ----

  _Why? _why;

  // The words in the box when it said so. Once a person writes on or sends
  // them, it has been read.
  String? _whyOver;

  void _goesOn() {
    if (_state != null || _why == null || _whyOver == box.text.text) return;
    if (_whyOver != null) {
      _why = null;
      _tell();
    }
  }

  /// The line over the box that says why it does not listen, for
  /// `CloudyComposer.line`; null while there is nothing to say.
  CloudyComposerLine? get line => switch (_why) {
    _Why.refused => CloudyComposerLine(
      words.refused,
      action: words.allow,
      onAction: () => unawaited(_allow()),
    ),
    _Why.taken => _again(words.taken, words.again),
    _Why.broken => _again(words.broken, words.again),
    _Why.interrupted when _state == null => _again(
      words.interrupted,
      words.goOn,
      tone: CloudyTone.plain,
    ),
    _Why.rested when _state == null => _again(
      words.rested,
      words.goOn,
      tone: CloudyTone.plain,
    ),
    _ => null,
  };

  CloudyComposerLine _again(
    String why,
    String action, {
    CloudyTone tone = CloudyTone.stopped,
  }) => CloudyComposerLine(why, tone: tone, action: action, onAction: start);

  Future<void> _allow() async {
    if (onAllow case final allow?) await _run('asking for permission', allow);
    if (!_disposed) start();
  }

  VoidCallback? _send;

  /// What stands in the box while somebody speaks, for
  /// `CloudyComposer.dictation`; null while nobody does. [onSend] is what the
  /// box's own arrow does: it runs once the words are in the box. Null leaves
  /// the arrow quiet.
  CloudyDictation? view({VoidCallback? onSend}) {
    _send = onSend;
    final state = _state;
    if (state == null) return null;
    final settled = state == CloudyDictationState.settled;
    final value = settled ? _draft : box.text.value;
    final (before, after) = _round(value);
    return CloudyDictation(
      state: state,
      level: level,
      heard: _heard,
      before: before,
      after: after,
      ending: _ending,
      note: _note,
      words: words,
      onKeep: keep,
      onDrop: drop,
      onSend: onSend == null
          ? null
          : () => unawaited(_finish(CloudyDictationEnd.send)),
      onGone: _gone,
    );
  }

  // The draft before and after the place `CloudyComposerController.add` writes
  // at.
  static (String, String) _round(TextEditingValue value) {
    final TextEditingValue(:text, :selection) = value;
    if (!selection.isValid) return (text, '');
    return (selection.textBefore(text), selection.textAfter(text));
  }

  // The page has gone with the box, and this has not.
  void _gone() => scheduleMicrotask(() {
    if (_disposed || _state == null) return;
    // Settled, they stand in the box, and nothing is sent from a page that is
    // gone.
    if (_state != CloudyDictationState.settled) _close();
    _save();
    _shut();
  });

  void _save() {
    final heard = _heard.trim();
    final open = _state != null && _state != CloudyDictationState.settled;
    if (heard.isNotEmpty && open) box.add(heard);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    _full?.cancel();
    _offer?.call();
    if (_state != null || _asking) {
      _close();
      _save();
      _shut();
    }
    // The recogniser may still say how loud it is; nobody hears it any more.
    level.removeListener(_sounds);
    box.text.removeListener(_goesOn);
    super.dispose();
  }
}

enum _Why { refused, taken, broken, interrupted, rested }

/// The microphone of a typing box, for `CloudyComposer.trailing`. While a voice
/// model loads its rim fills with it, and a model that did not load leaves the
/// rim red.
class CloudyMicrophoneButton extends StatelessWidget {
  /// The microphone of [voice].
  const CloudyMicrophoneButton(this.voice, {super.key});

  /// What it switches on.
  final CloudyDictationController voice;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: voice,
    builder: (context, _) {
      final model = voice._coming;
      final share = model == null ? null : model.share ?? 0;
      final failed = model?.state == CloudyDownloadState.failed;
      final label = voice.words.microphone;
      return CloudyLoadRim(
        share: share,
        whole: CloudyDictationController._ready(voice._models),
        wrong: failed,
        child: CloudyButton(
          icon: CloudyIcons.mic,
          semanticLabel: share == null || failed
              ? label
              : '$label, ${(share * 100).round()}%',
          variant: CloudyButtonVariant.secondary,
          onPressed: () {
            cloudySelectionTick(context);
            voice.press();
          },
        ),
      );
    },
  );
}

/// The voice models in the list the box grows into.
class _Models extends StatelessWidget {
  const _Models(this.voice);

  final CloudyDictationController voice;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CloudySpace.inset,
            CloudySpace.inset,
            CloudySpace.inset,
            CloudySpace.nested,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CloudySpace.cut,
            children: [
              Semantics(
                header: true,
                child: Text(
                  voice.words.models,
                  style: CloudyType.name.copyWith(color: p.text),
                ),
              ),
              Text(
                voice.words.needsModel,
                style: CloudyType.note.copyWith(color: p.text4),
              ),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: voice,
          builder: (context, _) => Column(
            children: [
              for (final model in voice.models) CloudyShelfDownloadRow(model),
            ],
          ),
        ),
      ],
    );
  }
}
