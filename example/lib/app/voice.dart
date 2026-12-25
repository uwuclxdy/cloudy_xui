// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Somebody who speaks, a recogniser that hears it, and the voice models it
// needs. An app has a speech package in the place of all of this; what the box
// shows of it is the package's.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/widgets.dart';

/// What somebody says: which words stand there after how many milliseconds,
/// and the careful reading of all of it.
class Take {
  /// Constructs the take.
  const Take(this.steps, this.careful);

  /// The quick readings; a later one may change an earlier word.
  final List<(int, String)> steps;

  /// The careful one.
  final String careful;
}

const String _shop =
    'okay so the shop has two pages where people can log in the normal one and';
const String _shopBoth =
    '$_shop the one inside the checkout and both of them set their own cookie';
const String _shopWish =
    '$_shopBoth what i want is one place that does it for both so please move '
    'it out of';

/// What is said, one after the other.
const List<Take> takes = [
  Take(
    [
      (700, 'okay so'),
      (1100, 'okay so the shop has two pages'),
      (1700, 'okay so the shop has two pages where people can log in'),
      (2400, _shop),
      (3100, '$_shop the one inside the check out'),
      (3700, '$_shop the one inside the checkout and both of them'),
      (4500, _shopBoth),
      (5400, '$_shopBoth what i want is one'),
      (6200, '$_shopBoth what i want is one place that does it'),
      (7200, _shopWish),
      (8200, '$_shopWish the pages and into the session file'),
      (
        9400,
        '$_shopWish the pages and into the session file and then run all the '
            'tests again',
      ),
    ],
    'Okay, so the shop has two pages where people can log in, the normal one '
    'and the one inside the checkout, and both of them set their own cookie. '
    'What I want is one place that does it for both. So please move it out of '
    'the pages and into the session file, and then run all the tests again.',
  ),
  Take([
    (900, 'can'),
    (1200, 'can you'),
    (1700, 'can you clear'),
    (2050, 'can you clear the cook'),
    (2450, 'can you clear the cookie'),
    (2900, 'can you clear the cookie on the'),
    (3400, 'can you clear the cookie on the next page'),
    (3900, 'can you clear the cookie on the next page two'),
    (4500, 'can you clear the cookie on the next page too'),
    (7300, 'can you clear the cookie on the next page too and'),
    (7700, 'can you clear the cookie on the next page too and right'),
    (8100, 'can you clear the cookie on the next page too and write a test'),
  ], 'Can you clear the cookie on the next page too, and write a test?'),
  Take([
    (800, 'also'),
    (1200, 'also look at the'),
    (1700, 'also look at the log out'),
    (2300, 'also look at the logout page'),
    (3100, 'also look at the logout page it has the same'),
    (3700, 'also look at the logout page it has the same bug'),
  ], 'Also look at the logout page, it has the same bug.'),
];

/// Stands in for a speech package: a microphone and what understands it.
class Recogniser {
  /// Says what it hears to [onHeard] and how loud it is to [onLevel].
  Recogniser({required this.onHeard, required this.onLevel});

  /// Hears all that was understood so far.
  final ValueChanged<String> onHeard;

  /// Hears how loud it is.
  final ValueChanged<double> onLevel;

  /// What came of asking for the microphone.
  CloudyMicrophone microphone = CloudyMicrophone.open;

  /// Whether the voice is too far away to be understood.
  bool far = false;

  /// Which of [takes] is said next.
  static int next = 0;

  Take? _take;
  String _heard = '';
  Timer? _clock;

  /// Opens the microphone.
  Future<CloudyMicrophone> open() async {
    if (microphone != CloudyMicrophone.open) return microphone;
    final take = _take = takes[next++ % takes.length];
    var at = 0;
    _heard = '';
    _clock?.cancel();
    const beat = 40;
    _clock = Timer.periodic(const Duration(milliseconds: beat) * timeDilation, (
      clock,
    ) {
      final now = (clock.tick * beat).toDouble();
      onLevel(_loud(take, now) * (far ? 0.14 : 1));
      if (far) return;
      while (at < take.steps.length && take.steps[at].$1 <= now) {
        onHeard(_heard = take.steps[at++].$2);
      }
    });
    return CloudyMicrophone.open;
  }

  // Each word is there a little after it was said.
  static double _loud(Take take, double now) {
    var had = take.steps.first.$1 - 560.0;
    var words = 0;
    for (final (ms, said) in take.steps) {
      final to = ms - 240.0;
      final from = math.max(had, ms - 900.0);
      final all = said.split(' ').length;
      if (now >= from && now < to) {
        // Two words at a time, a breath between, and no two times as loud.
        final at = (now - from) / (to - from) * math.max(1, (all - words) / 2);
        final word = at % 1;
        if (word > 0.8) return 0.02;
        double chance(double seed) => (math.sin(seed) * 43758.5453) % 1;
        final stress = 0.35 + 0.65 * chance(at.floor() * 12.9898 + ms);
        final sound = 0.6 + 0.4 * chance((now / 60).floor() * 78.233 + ms);
        return stress * sound * math.sqrt(math.sin(math.pi * word / 0.8));
      }
      had = to;
      words = all;
    }
    return 0.02;
  }

  /// Closes the microphone and reads all of it once more.
  Future<String?> finish() async {
    await close();
    await Future<void>.delayed(
      const Duration(milliseconds: 700) * timeDilation,
    );
    final take = _take;
    if (take == null || _heard.isEmpty) return null;
    if (_heard == take.steps.last.$2) return take.careful;
    // Stopped half way, only its beginning and its end are put right.
    return '${_heard[0].toUpperCase()}${_heard.substring(1)}.';
  }

  /// Closes the microphone.
  Future<void> close() async {
    _clock?.cancel();
    onLevel(0);
  }
}

/// The voice models of the phone and how far each is.
class VoiceModels extends ChangeNotifier {
  /// Constructs the phone's models; [ready] with one of them on it.
  VoiceModels({bool ready = false}) {
    if (ready) _states['Small'] = CloudyDownloadState.ready;
  }

  /// This phone's.
  static final VoiceModels phone = VoiceModels();

  final Map<String, CloudyDownloadState> _states = {
    'Small': CloudyDownloadState.none,
    'Accurate': CloudyDownloadState.none,
  };
  final Map<String, double> _shares = {};
  Timer? _clock;

  /// Whether the next download stops half way.
  bool breaks = false;

  /// Turns [breaks] on and off.
  void setBreaks({required bool on}) {
    breaks = on;
    notifyListeners();
  }

  void _set(String name, CloudyDownloadState state) {
    _states[name] = state;
    if (state == CloudyDownloadState.none) _shares.remove(name);
    if (_states.values.contains(CloudyDownloadState.loading)) {
      _clock ??= Timer.periodic(
        const Duration(milliseconds: 120) * timeDilation,
        (_) => _step(),
      );
    } else {
      _clock?.cancel();
      _clock = null;
    }
    notifyListeners();
  }

  void _step() {
    for (final (name, size, _) in _all) {
      if (_states[name] != CloudyDownloadState.loading) continue;
      final share = _shares[name] = (_shares[name] ?? 0) + 4 / size;
      if (share >= 1) {
        _shares.remove(name);
        _set(name, CloudyDownloadState.ready);
      } else if (breaks && share > 0.4) {
        breaks = false;
        _set(name, CloudyDownloadState.failed);
      }
    }
    notifyListeners();
  }

  static const List<(String, int, String)> _all = [
    ('Small', 103, 'Quick, now and then a wrong word'),
    ('Accurate', 317, 'Fewer wrong words'),
  ];

  /// A row for each.
  List<CloudyDownloadRow> get rows => [
    for (final (name, size, note) in _all)
      CloudyDownloadRow(
        name: name,
        size: '$size MB',
        note: note,
        reason: 'The download stopped.',
        state: _states[name]!,
        share: _shares[name],
        onLoad: () => _set(name, CloudyDownloadState.loading),
        onPause: () => _set(name, CloudyDownloadState.paused),
        onDelete: () => _set(name, CloudyDownloadState.none),
      ),
  ];

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
}

/// A box that can be spoken into: the recogniser and the voice models given to
/// the package's controller.
class Speaker {
  /// Speaks into [box] with the models of [models].
  Speaker(CloudyComposerController box, {VoiceModels? models})
    : models = models ?? VoiceModels.phone {
    voice = CloudyDictationController(
      box: box,
      words: const CloudyDictationWords(
        needsModel: 'Needs a voice model. English only, on this phone.',
      ),
      onListen: () => recogniser.open(),
      onFinish: () => recogniser.finish(),
      onCancel: () => recogniser.close(),
      onAllow: () async => recogniser.microphone = CloudyMicrophone.open,
    );
    this.models.addListener(_changed);
    _changed();
  }

  /// What the phone has.
  final VoiceModels models;

  /// What the box shows.
  late final CloudyDictationController voice;

  /// What hears it.
  late final Recogniser recogniser = Recogniser(
    onHeard: voice.hear,
    onLevel: (loud) => voice.level.value = loud,
  );

  void _changed() => voice.models = models.rows;

  /// Ends it.
  void dispose() {
    models.removeListener(_changed);
    unawaited(recogniser.close());
    voice.dispose();
  }
}
