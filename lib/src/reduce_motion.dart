// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The one reading of reduced motion every family makes. `MediaQuery`'s
// disable-animations flag is the Android and web setting, which an app can
// force either way; the platform's Reduce Motion (raised by iOS) is not
// carried by `MediaQueryData`, and an app cannot force it off. Exported, so
// an app's own motion reads the same answer.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Whether motion reduces under [context]: `MediaQuery`'s disable-animations
/// flag, or the platform's Reduce Motion.
///
/// [context] depends on both. At the first frame after a Reduce Motion flip,
/// a reader in the binding's tree gets `didChangeDependencies` and a rebuild,
/// as a `MediaQuery` change gives it; a reader under another `BuildOwner`
/// gets the rebuild only, so a `State` reading in `didChangeDependencies`
/// there misses the flip.
bool cloudyReduceMotion(BuildContext context) =>
    _reduces(context, flag: MediaQuery.disableAnimationsOf(context));

/// [cloudyReduceMotion] for a [context] that may sit under no `MediaQuery`,
/// where the flag reads off.
bool cloudyMaybeReduceMotion(BuildContext context) => _reduces(
  context,
  flag: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
);

// The platform read comes first so the reader always registers.
bool _reduces(BuildContext context, {required bool flag}) =>
    _ReduceMotionReaders.instance.read(context as Element) || flag;

/// The elements that read Reduce Motion, notified as an inherited widget
/// notifies its dependents: no inherited widget above the families carries
/// the setting, and `MediaQuery.fromView` does not change on it.
final class _ReduceMotionReaders with WidgetsBindingObserver {
  static final instance = _ReduceMotionReaders().._listen();

  void _listen() => WidgetsBinding.instance.addObserver(this);

  // The web engine raises Reduce Motion only together with disable-animations
  // (both from `prefers-reduced-motion`), so there `MediaQuery`'s flag alone
  // speaks for it, and an app keeps forcing it either way.
  static bool get _platformReduces =>
      !kIsWeb &&
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .reduceMotion;

  bool _on = _platformReduces;

  // Weak, as an element's dependency on an inherited widget ends with the
  // element: an unmounted reader is dropped at the next sweep.
  final _registered = Expando<bool>();
  final _readers = <WeakReference<Element>>[];
  int _sweepAt = _minSweep;
  static const _minSweep = 64;

  bool read(Element element) {
    if (kIsWeb) return false;
    if (_registered[element] == null) {
      _registered[element] = true;
      _readers.add(WeakReference(element));
      if (_readers.length >= _sweepAt) {
        _sweep();
        _sweepAt = math.max(_minSweep, _readers.length * 2);
      }
    }
    return _platformReduces;
  }

  void _sweep() => _readers.removeWhere((r) => !(r.target?.mounted ?? false));

  int? _pending;

  // The notify waits for the next frame's transient callbacks: by then the
  // last frame's finalizeTree has unmounted what it deactivated, a burst of
  // flips reads as its last value, and while frames are paused it waits for
  // the resume. The rebuild still paints in that frame.
  @override
  void didChangeAccessibilityFeatures() {
    if (_pending != null || _platformReduces == _on) return;
    _pending = SchedulerBinding.instance.scheduleFrameCallback(_notify);
  }

  void _notify(Duration _) {
    _pending = null;
    final on = _platformReduces;
    if (on == _on) return;
    _on = on;
    _sweep();
    final root = WidgetsBinding.instance.rootElement;
    final owner = root?.owner;
    final readers = [for (final r in _readers) ?r.target];
    if (root == null || owner == null || readers.isEmpty) return;
    // `didChangeDependencies` may run only inside a build scope, as an
    // inherited widget's own rebuild calls it; the root's scope holds every
    // reader of the binding's tree.
    owner.buildScope(root, () {
      for (final e in readers) {
        // A host's own build outside a frame (a direct `buildScope`) can leave
        // a reader inactive here: it unmounts at this frame's end, or its
        // activation reruns `didChangeDependencies`. Past debug the call is a
        // no-op on it, and `debugIsActive` reads false for every element.
        if (kDebugMode && !e.debugIsActive) continue;
        if (e.owner == owner) {
          e.didChangeDependencies();
        } else {
          e.markNeedsBuild();
        }
      }
    });
  }
}
