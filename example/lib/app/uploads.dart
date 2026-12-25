// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The files in a typing box, on their way to the computer.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart';

/// One file. The same one stands in the box and later on the message.
class Upload {
  /// The file [name] of [megabytes].
  Upload(this.name, this.megabytes, {this.picture});

  /// Its name.
  final String name;

  /// How large it is.
  final double megabytes;

  /// Which picture of the phone it is; null for any other file.
  final int? picture;

  /// The most the computer takes.
  static const int most = 30;

  /// Whether the computer does not take it.
  bool get tooLarge => megabytes > most;

  /// How large it is, in words.
  String get size => megabytes < 1
      ? '${(megabytes * 1000).round()} KB'
      : '${megabytes.toStringAsFixed(megabytes < 10 ? 1 : 0)} MB';

  /// How far it is.
  CloudyAttachmentState state = CloudyAttachmentState.arriving;

  /// How much of it has gone, 0 to 1.
  double share = 0;

  bool get _coming =>
      state == CloudyAttachmentState.arriving ||
      state == CloudyAttachmentState.loading;
}

/// The files in one box.
class Uploads extends ChangeNotifier {
  final List<Upload> _files = [];
  final Set<Timer> _timers = {};
  bool _failsOnce = true;

  /// The files, first to last.
  List<Upload> get files => List.unmodifiable(_files);

  /// How much of them is there; null when nothing is on its way.
  double? get share {
    if (!_files.any((file) => file._coming)) return null;
    final gone = _files.fold(0.0, (sum, f) => sum + (f._coming ? f.share : 1));
    return gone / _files.length;
  }

  /// Whether one of them keeps a message from going.
  bool get blocks => _files.any((file) => file.state.blocks);

  /// How each of them stands, for the line of the box.
  Iterable<CloudyFileStand> get stands => _files.map(
    (file) => (
      name: file.name,
      state: file.state,
      why: file.tooLarge ? 'Too large. The most is ${Upload.most} MB.' : null,
    ),
  );

  /// Adds [file] and loads it.
  void add(Upload file) {
    _files.add(file);
    if (file.tooLarge) file.state = CloudyAttachmentState.refused;
    notifyListeners();
    if (!file.tooLarge) _after(260, () => load(file));
  }

  /// Loads [file]. The first log breaks off once, as a train goes into a
  /// tunnel.
  void load(Upload file) {
    file
      ..state = CloudyAttachmentState.loading
      ..share = 0;
    notifyListeners();
    _after(180, () => _step(file));
  }

  /// Loads all of them that did not come, or are not there any more.
  void loadAgain() =>
      _files.where((file) => file.state.retries).toList().forEach(load);

  void _step(Upload file) {
    if (!_files.contains(file)) return;
    file.share += 0.2;
    if (_failsOnce && file.name.endsWith('.log') && file.share > 0.5) {
      _failsOnce = false;
      file.state = CloudyAttachmentState.failed;
    } else if (file.share >= 1) {
      file.state = CloudyAttachmentState.ready;
      _after(_kept, () => _expire(file));
    } else {
      _after(180, () => _step(file));
    }
    notifyListeners();
  }

  // The computer drops a file nobody has sent after a while: here soon, that it
  // can be seen.
  static const int _kept = 120000;

  void _expire(Upload file) {
    if (!_files.contains(file)) return;
    file.state = CloudyAttachmentState.expired;
    notifyListeners();
  }

  /// Takes [file] out.
  void remove(Upload file) {
    _files.remove(file);
    notifyListeners();
  }

  /// Takes out the ones that cannot go, or [all] of them.
  void removeRefused({bool all = false}) {
    _files.removeWhere(
      (file) => all || file.state == CloudyAttachmentState.refused,
    );
    notifyListeners();
  }

  /// Hands all of them over to a message.
  List<Upload> take() {
    final taken = [..._files];
    _files.clear();
    notifyListeners();
    return taken;
  }

  /// Puts back what a message that was not sent had.
  void giveBack(List<Upload> files) {
    _files.insertAll(0, files);
    notifyListeners();
  }

  void _after(int milliseconds, VoidCallback run) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: milliseconds), () {
      _timers.remove(timer);
      run();
    });
    _timers.add(timer);
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }
}
