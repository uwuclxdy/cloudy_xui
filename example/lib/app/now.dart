// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The line under what was said last in a session: what the agent does now, and
// once it is through, what can be done with its answer.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/prose.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The line of [session].
class SessionNow extends StatefulWidget {
  /// Constructs the line.
  const SessionNow(this.session, {required this.studio, super.key});

  /// The session.
  final Session session;

  /// The app's store.
  final Studio studio;

  @override
  State<SessionNow> createState() => _SessionNowState();
}

class _SessionNowState extends State<SessionNow> {
  Session get _session => widget.session;

  late final Listenable _all = Listenable.merge([
    _session.doing,
    _session.said,
    _session.answering,
    widget.studio.online,
  ]);

  // A made-up voice: a real app hands the words to the phone's own.
  CloudyReadAloudState _readAloud = CloudyReadAloudState.silent;
  Timer? _voice;

  @override
  void initState() {
    super.initState();
    _session.answering.addListener(_hush);
  }

  @override
  void dispose() {
    _session.answering.removeListener(_hush);
    _voice?.cancel();
    super.dispose();
  }

  void _hush() {
    _voice?.cancel();
    if (_readAloud != CloudyReadAloudState.silent) {
      _turn(CloudyReadAloudState.silent);
    }
  }

  void _turn(CloudyReadAloudState to) => setState(() => _readAloud = to);

  void _read() {
    if (_readAloud != CloudyReadAloudState.silent) return _hush();
    _turn(CloudyReadAloudState.loading);
    _voice = Timer(const Duration(milliseconds: 900), () {
      _turn(CloudyReadAloudState.reading);
      _voice = Timer(Duration(milliseconds: 55 * _answer.length), _hush);
    });
  }

  /// All the agent said since the person's last message.
  String get _answer =>
      [for (final said in _session.said.answer) plainOf(said.text)]
          .join('\n\n');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _all,
    builder: (context, _) {
      final (:mood, :words, :spoken) = _session.doing.value;
      return Row(
        children: [
          Expanded(
            // The one cat of the page. He stays under what was said last and
            // turns from one mood into the next there.
            child: CloudyNowLine(
              // Without a connection nobody knows how somebody at rest is.
              mood: words == null && !widget.studio.online.value
                  ? CloudyCaretMood.unknown
                  : mood,
              words: words,
              semanticLabel: spoken ?? _session.card.stateName,
            ),
          ),
          CloudyAnswerTools(
            shown: !_session.answering.value && _session.said.last is Told,
            readAloud: _readAloud,
            onReadAloud: _read,
            onCopy: () => Clipboard.setData(ClipboardData(text: _answer)),
          ),
        ],
      );
    },
  );
}
