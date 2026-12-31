// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The typing boxes: the one of a chat, and the one under the list that starts a
// session.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/account.dart';
import 'package:cloudy_xui_example/app/chat_page.dart';
import 'package:cloudy_xui_example/app/content.dart';
import 'package:cloudy_xui_example/app/file_tile.dart';
import 'package:cloudy_xui_example/app/picks.dart';
import 'package:cloudy_xui_example/app/said.dart';
import 'package:cloudy_xui_example/app/session.dart';
import 'package:cloudy_xui_example/app/studio.dart';
import 'package:cloudy_xui_example/app/voice.dart';
import 'package:material_ui/material_ui.dart';

/// The box of a chat.
class ChatBox extends StatefulWidget {
  /// Constructs the box of [session].
  const ChatBox(
    this.session, {
    required this.studio,
    required this.onSent,
    super.key,
  });

  /// The session.
  final Session session;

  /// The app's store.
  final Studio studio;

  /// Runs with the id of what was sent.
  final ValueChanged<Object> onSent;

  @override
  State<ChatBox> createState() => _ChatBoxState();
}

class _ChatBoxState extends State<ChatBox> {
  late final Speaker _speaker = Speaker(_box);
  bool _waits = false;

  Session get _session => widget.session;
  Studio get _studio => widget.studio;
  CloudyComposerController get _box => _session.box;
  CloudyDictationController get _voice => _speaker.voice;

  @override
  void initState() {
    super.initState();
    _session.uploads.addListener(_sendWaiting);
    _studio.model.addListener(_modelled);
  }

  // Another model may take files, and a message that waits may not.
  void _modelled() {
    _asked = false;
    _sendWaiting();
  }

  @override
  void dispose() {
    _studio.model.removeListener(_modelled);
    _session.uploads.removeListener(_sendWaiting);
    _speaker.dispose();
    super.dispose();
  }

  void _sendWaiting() {
    if (!_waits) return;
    // Nothing goes out without a file it should have had.
    if (_blocked) return setState(() => _waits = false);
    if (_session.uploads.share == null) _send();
  }

  // While files are still loading it goes once they are there; a second press
  // takes that back.
  void _send() {
    if (_session.uploads.share != null) {
      return setState(() => _waits = !_waits);
    }
    setState(() => _waits = _asked = false);
    // The files are the message's before the words take off, so both fly.
    final files = _session.uploads.files;
    final asked = Asked(_box.text.text.trim(), files: files);
    _box
      ..take(id: asked.id)
      ..close();
    _session.uploads.take();
    _studio.send(_session, asked);
    widget.onSent(asked.id);
  }

  // Why the picked model takes no files, and whether somebody asked.
  String? get _noFiles => noFiles(_studio.model.value);
  bool _asked = false;

  bool get _blocked =>
      _session.uploads.blocks ||
      (_noFiles != null && _session.uploads.files.isNotEmpty);

  Widget? get _line {
    final uploads = _session.uploads;
    final files = CloudyComposerLine.files(
      uploads.stands,
      off: _noFiles,
      onRetry: uploads.loadAgain,
      onRemove: () => uploads.removeRefused(all: _noFiles != null),
    );
    if (files != null) return files;
    return switch ((_session.refusal.value, _noFiles)) {
      (final refusal?, _) => CloudyComposerLine(refusal),
      _ when _waits => const CloudyComposerLine(
        'Goes out when the files have loaded.',
        tone: CloudyTone.plain,
      ),
      (_, final why?) when _asked => CloudyComposerLine(
        why,
        tone: CloudyTone.plain,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _session.answering,
      _session.refusal,
      _session.uploads,
      _studio.model,
      _studio.leave,
      _voice,
    ]),
    builder: (context, _) => CloudyComposer(
      controller: _box,
      hint: _session.answering.value ? 'Queue a message' : 'Message',
      leading: AddFileButton(
        uploads: _session.uploads,
        why: _noFiles,
        onWhy: (why) => setState(() => _asked = why != null),
      ),
      tools: [modelTool(_studio.model), leaveTool(_studio.leave)],
      trailing: CloudyMicrophoneButton(_voice),
      attachments: [
        for (final file in _session.uploads.files)
          FileTile(
            file,
            key: ValueKey(file),
            uploads: _session.uploads,
            off: _noFiles == null ? null : 'Not for Haiku',
          ),
      ],
      line: _line ?? _voice.line,
      share: _waits ? _session.uploads.share : null,
      onSend: _blocked ? null : _send,
      onStop: _session.answering.value ? () => _studio.stop(_session) : null,
      dictation: _voice.view(onSend: _blocked ? null : _send),
    ),
  );
}

/// The box under the list. What is sent from it flies into the chat that opens.
class NewSessionBox extends StatefulWidget {
  /// Constructs the box.
  const NewSessionBox(this.studio, {super.key});

  /// The app's store.
  final Studio studio;

  @override
  State<NewSessionBox> createState() => _NewSessionBoxState();
}

class _NewSessionBoxState extends State<NewSessionBox> {
  late final Speaker _speaker = Speaker(_box);
  String? _why;

  // Both are the app's: another tab takes the box away and brings it back.
  CloudyComposerController get _box => widget.studio.draft;
  ValueNotifier<int> get _folder => widget.studio.startIn;
  Accounts get _accounts => widget.studio.accounts;
  CloudyDictationController get _voice => _speaker.voice;

  @override
  void initState() {
    super.initState();
    _box.addListener(_opened);
  }

  // Whoever goes on to write has read why.
  void _opened() {
    if (_box.open && _why != null) setState(() => _why = null);
  }

  @override
  void dispose() {
    _box.removeListener(_opened);
    _speaker.dispose();
    super.dispose();
  }

  void _start() {
    final asked = Asked(_box.text.text.trim());
    _box
      ..take(id: asked.id)
      ..close();
    setState(() => _why = null);
    final session = widget.studio.start(
      asked,
      folder: folders[_folder.value],
      account: widget.studio.startOn.value ?? _accounts.inUse.name,
    );
    unawaited(
      Navigator.push(
        context,
        CloudyPageRoute<void>(
          from: 'new session',
          builder: (_) => ChatPage(session, studio: widget.studio),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _folder,
      widget.studio.startOn,
      _accounts,
      _voice,
    ]),
    builder: (context, _) => CloudyComposer(
      id: 'new session',
      dimsPage: true,
      controller: _box,
      hint: 'Start a session',
      leading: AddFileButton(
        why: 'Files can be added once the session runs.',
        onWhy: (why) => setState(() => _why = why),
      ),
      tools: [
        folderTool(
          _folder,
          sessions: (name) => widget.studio.inFolder(name).count,
        ),
        accountTool(widget.studio.startOn, _accounts),
      ],
      trailing: CloudyMicrophoneButton(_voice),
      dictation: _voice.view(onSend: _start),
      line: switch (_why) {
        final why? => CloudyComposerLine(why, tone: CloudyTone.plain),
        null => _voice.line,
      },
      onSend: _start,
    ),
  );
}
