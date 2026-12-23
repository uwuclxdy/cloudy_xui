// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The copy affordances' one rule (components.css `.copy-chip` and
// `.code-copy`, ui.js `initCodeCopy`): one clipboard write at a time, the
// press keeping its own outcome through any rebuild of the widget that holds
// it, a failure sent to the developer log, the outcome standing for the code
// block's 1200ms beat, and the glyph that shows it.
import 'dart:async';
import 'dart:developer' as developer;

import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The copy affordance's glyph and label: its rest look, the hold's check or
/// failed glyph, or the copy glyph fading back in.
enum CloudyCopyBeatState {
  /// The copy glyph and the rest label.
  rest,

  /// The check and `Copied`.
  copied,

  /// The error glyph and `Couldn't copy`.
  failed,

  /// The copy glyph fading back in at the hold's end.
  returning,
}

/// The copy chip's and the code block's shared beat.
///
/// The widget's state owns one instance, so a press keeps its own outcome
/// through any rebuild: a rebuild hands the next press another write, while
/// the pending one settles into this beat. An outcome stands for the code
/// block's 1200ms beat, restarted by a copy inside it.
final class CloudyCopyBeat extends ChangeNotifier {
  /// Constructs the beat; a failed write is logged under [logName].
  // ignore: unnecessary_type_name_in_constructor
  CloudyCopyBeat({required this.logName});

  /// The developer log name of the widget that holds the beat.
  final String logName;

  /// The current beat: rest, the check, the failed glyph, or the copy glyph
  /// returning.
  CloudyCopyBeatState get state => _state;
  CloudyCopyBeatState _state = CloudyCopyBeatState.rest;

  bool _pending = false;
  Timer? _hold;
  bool _disposed = false;

  /// Runs [write] for one press and shows its outcome; a null [write], or a
  /// press while a write is pending, runs nothing.
  void copy(FutureOr<void> Function()? write) {
    if (write == null || _pending) return;
    _pending = true;
    FutureOr<void>? outcome;
    try {
      outcome = write();
    } on Object catch (error, stack) {
      _fail(error, stack);
      return;
    }
    if (outcome is Future) {
      unawaited(
        outcome.then<void>((_) => _settle(failed: false), onError: _fail),
      );
    } else {
      _settle(failed: false);
    }
  }

  void _fail(Object error, StackTrace stack) {
    developer.log(
      'onCopy failed',
      name: logName,
      error: error,
      stackTrace: stack,
    );
    _settle(failed: true);
  }

  // The outcome stands for the hold, then the copy glyph fades back in.
  void _settle({required bool failed}) {
    if (_disposed) return;
    _pending = false;
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 1200), () {
      _state = CloudyCopyBeatState.returning;
      notifyListeners();
    });
    _state = failed ? CloudyCopyBeatState.failed : CloudyCopyBeatState.copied;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _hold?.cancel();
    super.dispose();
  }
}

/// The glyph a copy affordance shows for [state], in the ambient icon theme.
///
/// The check or the failed glyph pops in on `.code-copy`'s check-pop (scale
/// 0.6 and opacity 0 up to rest; on Android the scale on the fast spring), and
/// the copy glyph fades back in when the hold ends. Reduced motion drops both,
/// as the web's `animation: none` does.
class CloudyCopyGlyph extends StatelessWidget {
  /// Constructs the glyph for [state].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCopyGlyph({required this.state, super.key});

  /// The beat's state.
  final CloudyCopyBeatState state;

  @override
  Widget build(BuildContext context) {
    final reduce = cloudyReduceMotion(context);
    if (state == CloudyCopyBeatState.rest) {
      return const CloudyIcon(CloudyIcons.copy);
    }
    final pop = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
    );
    final glyph = switch (state) {
      CloudyCopyBeatState.copied => CloudyIcons.check,
      CloudyCopyBeatState.failed => CloudyIcons.error,
      _ => null,
    };
    final icon = glyph == null
        ? const CloudyIcon(CloudyIcons.copy)
        : TweenAnimationBuilderPreserved<double>(
            tween: Tween<double>(begin: reduce ? 1 : 0, end: 1),
            duration: reduce ? Duration.zero : pop.duration,
            curve: reduce ? Curves.linear : pop.move,
            builder: (context, t, child) =>
                Transform.scale(scale: 0.6 + 0.4 * t, child: child),
            child: CloudyIcon(glyph),
          );
    return TweenAnimationBuilderPreserved<double>(
      key: ValueKey(state),
      tween: Tween<double>(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : CloudyMotion.near,
      curve: reduce ? Curves.linear : CloudyMotion.easeOut,
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: icon,
    );
  }
}
