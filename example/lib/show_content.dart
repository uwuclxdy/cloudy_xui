// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the content families are for, on the pages of a small app that looks
// after a home server: an answer that arrives word by word (prose, code), the
// server's own page (pills, notices, a log, an address to copy) and a page with
// nothing on it yet.
// PLACEHOLDER(copy): every word on these pages.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Puts [text] on the clipboard; its future says whether it got there.
Future<void> _copy(String text) => Clipboard.setData(ClipboardData(text: text));

/// The server's page: where the app starts.
class ServerPage extends StatefulWidget {
  /// Constructs the page.
  const ServerPage({super.key});

  @override
  State<ServerPage> createState() => _ServerPageState();
}

/// What can be wrong with the server.
enum _Trouble { disk, update, offline }

class _ServerPageState extends State<ServerPage> {
  final Set<_Trouble> _troubles = {_Trouble.disk, _Trouble.update};
  bool _tipShown = true;
  static const List<String> _allFilters = ['Errors', 'Last night', 'Disk 2'];
  List<String> _filters = _allFilters;
  String _accent = _colours.first;

  static const List<String> _colours = ['Blue', 'Orange', 'Purple', 'Green'];

  static const String _address = 'attic-server.home-net.example.net:8443';

  void _toggle(_Trouble trouble) =>
      setState(() => _troubles.remove(trouble) ? null : _troubles.add(trouble));

  void _open(Widget page) => unawaited(
    Navigator.push(context, CloudyPageRoute<void>(builder: (_) => page)),
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const names = {
      _Trouble.disk: 'Failed disk',
      _Trouble.update: 'Update',
      _Trouble.offline: 'No answer',
    };
    final offline = _troubles.contains(_Trouble.offline);
    final open = _troubles.length;
    return CloudyScreen(
      head: CloudyTopBar(
        title: 'Attic server',
        onBack: wayBack(context),
        mark: CloudyIconTile(
          offline ? CloudyIcons.warning : CloudyIcons.console,
          variant: offline
              ? CloudyIconTileVariant.warning
              : CloudyIconTileVariant.success,
        ),
        end: CloudyTag(
          'Ask',
          variant: CloudyTagVariant.chosen,
          semanticLabel: 'Ask about the server',
          onTap: () => _open(const AnswerPage()),
        ),
      ),
      body: (context, padding) => ListView(
        padding: padding + const EdgeInsets.only(bottom: CloudySpace.text),
        children: [
          CloudyNotices(
            margin: const EdgeInsets.only(bottom: CloudySpace.between),
            notices: [
              if (_troubles.contains(_Trouble.update))
                CloudyCallout(
                  key: const ValueKey(_Trouble.update),
                  title: 'An update is ready',
                  body: 'Version 4.2 restarts the server once.',
                  actions: [
                    CloudyButton(
                      label: 'Update tonight',
                      onPressed: () => _toggle(_Trouble.update),
                    ),
                  ],
                ),
              if (_troubles.contains(_Trouble.offline))
                CloudyCallout(
                  key: const ValueKey(_Trouble.offline),
                  variant: CloudyCalloutVariant.warning,
                  title: 'The server is unreachable',
                  body: '$_address did not answer.',
                  bodySpan: TextSpan(
                    children: [
                      CloudyProse.address(_address),
                      const TextSpan(text: ' did not answer.'),
                    ],
                  ),
                ),
              if (_troubles.contains(_Trouble.disk))
                CloudyCallout(
                  key: const ValueKey(_Trouble.disk),
                  variant: CloudyCalloutVariant.danger,
                  title: 'A disk has failed',
                  body: 'Disk 2 of 4 stopped at 03:12. The backup is whole.',
                  actions: [
                    CloudyButton(
                      label: 'Take it out',
                      onPressed: () => _toggle(_Trouble.disk),
                    ),
                  ],
                ),
            ],
          ),
          CloudyBlock(
            children: [
              // What the pills say is only read here.
              CloudyBlockRow(
                child: CloudyTags(
                  tags: [
                    CloudyTag(
                      offline ? 'Unreachable' : 'Live',
                      key: const ValueKey('state'),
                      variant: offline
                          ? CloudyTagVariant.warning
                          : CloudyTagVariant.success,
                      dot: true,
                    ),
                    const CloudyTag('4 disks'),
                    if (open > 0)
                      CloudyTag(
                        open == 1 ? '1 open notice' : '$open open notices',
                        key: const ValueKey('notices'),
                      ),
                  ],
                ),
              ),
              // These are buttons.
              CloudyBlockRow(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: CloudySpace.point,
                  children: [
                    Text(
                      'Try a notice',
                      style: CloudyType.note.copyWith(color: p.text3),
                    ),
                    CloudyTags(
                      tags: [
                        for (final trouble in _Trouble.values)
                          CloudyTag(
                            names[trouble]!,
                            variant: _troubles.contains(trouble)
                                ? CloudyTagVariant.chosen
                                : CloudyTagVariant.standard,
                            onTap: () => _toggle(trouble),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              CloudyBlockRow(
                child: Row(
                  children: [
                    const CloudyAvatar(
                      label: 'MO',
                      semanticLabel: 'Mira Osei',
                      presence: CloudyAvatarPresence.online,
                    ),
                    const SizedBox(width: CloudySpace.inset),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mira',
                            style: CloudyType.row.copyWith(color: p.text),
                          ),
                          Text(
                            'Looks after it this week',
                            style: CloudyType.note.copyWith(color: p.text3),
                          ),
                        ],
                      ),
                    ),
                    const CloudyTag('Backups'),
                  ],
                ),
              ),
              CloudyBlockRow(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CloudyCopyChip(
                    value: _address,
                    onCopy: () => _copy(_address),
                  ),
                ),
              ),
            ],
          ),
          const _Group('Last night'),
          CloudyCallout(
            strip: true,
            shown: _tipShown,
            body: 'Only errors are kept for a week.',
            actions: [
              CloudyButton(
                label: 'Keep all',
                onPressed: () => setState(() => _tipShown = false),
              ),
            ],
          ),
          CloudyTags(
            margin: const EdgeInsets.symmetric(
              vertical: CloudySpace.between,
              horizontal: CloudySpace.inset,
            ),
            tags: [
              for (final filter in _filters)
                CloudyTag(
                  filter,
                  variant: CloudyTagVariant.accent,
                  onRemove: () => setState(
                    () => _filters = [
                      for (final other in _filters)
                        if (other != filter) other,
                    ],
                  ),
                  removeLabel: 'Remove $filter filter',
                ),
              if (_filters.length < _allFilters.length)
                CloudyTag(
                  'All filters',
                  onTap: () => setState(() => _filters = _allFilters),
                ),
            ],
          ),
          const CloudyLogView(
            head: CloudyCodeHead(
              fileName: '/var/log/attic/backup.log',
              language: '03:12',
            ),
            text:
                '03:11:58 copy 1,204 of 3,310\n'
                '03:12:04 disk 2: read error at sector 88412, trying again\n'
                '03:12:09 disk 2: gone\n'
                '03:12:10 copy goes on from disk 3',
          ),
          const _Group('Where it stands'),
          const CloudyImagePlaceholder(label: 'attic.jpg', aspectRatio: 2),
          const _Group('Its colour'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
            child: Wrap(
              spacing: CloudySpace.inset,
              runSpacing: CloudySpace.inset,
              children: [
                for (final (i, name) in _colours.indexed)
                  CloudySwatch(
                    color: p.chartSeries[i],
                    semanticLabel: 'Pick ${name.toLowerCase()}',
                    selected: name == _accent,
                    label: name,
                    onTap: () => setState(() => _accent = name),
                  ),
              ],
            ),
          ),
          const SizedBox(height: CloudySpace.text),
          CloudyBlock(
            children: [
              CloudyBlockRow.pressable(
                semanticLabel: 'Shares, none yet',
                onPressed: () => _open(const SharesPage()),
                child: Row(
                  children: [
                    const CloudySona(),
                    const SizedBox(width: CloudySpace.inset),
                    Expanded(
                      child: Text(
                        'Shares',
                        style: CloudyType.row.copyWith(color: p.text),
                      ),
                    ),
                    CloudyIcon(
                      Directionality.of(context) == TextDirection.ltr
                          ? CloudyIcons.chevronRight
                          : CloudyIcons.chevronLeft,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An answer that arrives a few words at a time, as a language model writes it.
class AnswerPage extends StatefulWidget {
  /// Constructs the page; [whole] shows the answer as it ends.
  const AnswerPage({super.key, this.whole = false});

  /// Whether the answer is there from the start.
  final bool whole;

  @override
  State<AnswerPage> createState() => _AnswerPageState();
}

class _AnswerPageState extends State<AnswerPage> {
  // The answer alone listens, so a word builds nothing of the page round it.
  late final ValueNotifier<int> _words = ValueNotifier(
    widget.whole ? _answerWords : 0,
  );
  Timer? _writer;

  @override
  void initState() {
    super.initState();
    if (!widget.whole) _write();
  }

  void _write() {
    _writer?.cancel();
    _writer = Timer.periodic(const Duration(milliseconds: 60), (writer) {
      _words.value += 2;
      if (_words.value >= _answerWords) writer.cancel();
    });
  }

  @override
  void dispose() {
    _writer?.cancel();
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: CloudyTopBar(
      title: 'Why the backup is slow',
      onBack: wayBack(context),
      end: CloudyTag(
        'Again',
        semanticLabel: 'Write the answer again',
        onTap: () {
          _words.value = 0;
          _write();
        },
      ),
    ),
    body: (context, padding) => ListView(
      padding: padding + const EdgeInsets.only(bottom: CloudySpace.text),
      children: [
        // The whole answer goes in again with each word; the blocks that say
        // what they said before cost nothing.
        ValueListenableBuilder(
          valueListenable: _words,
          builder: (context, words, _) => CloudyArrivingText(
            arriving: words < _answerWords,
            child: CloudyProse(children: _answer(words)),
          ),
        ),
      ],
    ),
  );
}

const String _timer = '''
[Unit]
Description=Copy the photos after the backup
After=backup.service

[Timer]
# was 01:00, while the backup still ran
OnCalendar=*-*-* 05:00:00
Persistent=true''';

/// A stretch of the answer's text.
typedef _Run = ({String text, bool code, bool strong});

_Run _say(String text) => (text: text, code: false, strong: false);
_Run _code(String text) => (text: text, code: true, strong: false);
_Run _strong(String text) => (text: text, code: false, strong: true);

/// The answer, block by block. A real app reads it from the model's markdown.
final List<(String, List<_Run>)> _blocks = [
  ('h1', [_say('Two copies at once')]),
  (
    'p',
    [
      _say('The backup takes '),
      _strong('50 minutes'),
      _say(' because two jobs read the same disk. The photo copy, '),
      _code('photo-copy.timer'),
      _say(', starts at one, and the backup is still at it then.'),
    ],
  ),
  ('h2', [_say('What happens at night')]),
  ('-', [_say('At one the photo copy starts to read')]),
  ('-', [_say('The backup falls from 88 to 14 MB a second')]),
  ('-', [_say('Both wait for the same arm, so both get slower')]),
  ('h2', [_say('What I would change')]),
  ('8', [_say('Start the photo copy after the backup')]),
  (
    '9',
    [
      _say('Keep the two apart: today both write to '),
      _code('/var/log/backup.log'),
      _say(', which is why the times looked wrong'),
    ],
  ),
  ('10', [_say('Look at it again in a week')]),
  (
    '>',
    [
      _say(
        'The disk itself is fine: its own test found no bad place on it at all.',
      ),
    ],
  ),
  ('p', [_say('This is the whole change to the timer:')]),
  ('code', [_say(_timer)]),
  ('h3', [_say('After that')]),
  (
    'p',
    [_say('I have not changed anything yet. Say so and I will put it in.')],
  ),
];

int _length(_Run run) => ' '.allMatches(run.text).length + 1;

final int _answerWords = _blocks
    .expand((block) => block.$2)
    .fold(0, (n, run) => n + _length(run));

/// The first [words] words of the answer, as blocks.
List<Widget> _answer(int words) {
  var left = words;
  final out = <Widget>[];
  final items = <Widget>[];
  int? first;
  void close() {
    if (items.isEmpty) return;
    out.add(
      CloudyProseList(
        ordered: first != null,
        start: first ?? 1,
        items: List.of(items),
      ),
    );
    items.clear();
    first = null;
  }

  for (final (kind, runs) in _blocks) {
    if (left <= 0) break;
    final shown = <_Run>[];
    for (final run in runs) {
      if (left <= 0) break;
      final length = _length(run);
      final text = left >= length
          ? run.text
          : run.text.split(' ').take(left).join(' ');
      shown.add((text: text, code: run.code, strong: run.strong));
      left -= length;
    }
    final text = shown.map((run) => run.text).join();
    final paragraph = CloudyProseParagraph(
      TextSpan(
        children: [
          for (final run in shown)
            if (run.code)
              CloudyProse.code(run.text)
            else
              TextSpan(
                text: run.text,
                style: run.strong
                    ? const TextStyle(fontWeight: CloudyType.w600)
                    : null,
              ),
        ],
      ),
    );
    final number = int.tryParse(kind);
    if (kind == '-' || number != null) {
      if (items.isEmpty) first = number;
      items.add(paragraph);
      continue;
    }
    close();
    out.add(switch (kind) {
      'h1' => CloudyProseHeading(level: 1, text: text),
      'h2' => CloudyProseHeading(level: 2, text: text),
      'h3' => CloudyProseHeading(level: 3, text: text),
      '>' => CloudyProseQuote(child: paragraph),
      'code' => CloudyCodeBlock(
        code: text,
        fileName: '/etc/systemd/system/photo-copy.timer',
        firstLine: 1,
        marks: _marks(text),
        onCopy: () => _copy(text),
      ),
      _ => paragraph,
    });
  }
  close();
  return out;
}

final RegExp _section = RegExp(r'^\[.*\]$', multiLine: true);
final RegExp _comment = RegExp(r'^#.*$', multiLine: true);

/// A highlighter for this one kind of file; an app brings its own.
List<CloudyCodeMark> _marks(String code) => [
  for (final match in _section.allMatches(code))
    CloudyCodeMark(match.start, match.end, CloudyCodeKind.keyword),
  for (final match in _comment.allMatches(code))
    CloudyCodeMark(match.start, match.end, CloudyCodeKind.comment),
];

/// A list with nothing in it yet, and the first start before it.
class SharesPage extends StatefulWidget {
  /// Constructs the page.
  const SharesPage({super.key});

  @override
  State<SharesPage> createState() => _SharesPageState();
}

class _SharesPageState extends State<SharesPage> {
  bool _known = false;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: CloudyTopBar(title: 'Shares', onBack: wayBack(context)),
    body: (context, padding) => LayoutBuilder(
      builder: (context, room) => SingleChildScrollView(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: room.deflate(padding).maxHeight,
          ),
          child: _known
              ? const CloudyEmptyState(
                  icon: CloudyIcons.folder,
                  title: 'No shares yet',
                  lede: 'A folder you share shows up here.',
                )
              : CloudyEmptyState(
                  icon: CloudyIcons.folder,
                  title: 'Share a folder',
                  lede:
                      'Whoever has the link can read it. You can take it back '
                      'at any time.',
                  action: CloudyButton(
                    label: 'Choose a folder',
                    variant: CloudyButtonVariant.fill,
                    onPressed: () => setState(() => _known = true),
                  ),
                  secondAction: CloudyButton(
                    label: 'Not now',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
        ),
      ),
    ),
  );
}

/// The heading over a group, on the text's own edge.
class _Group extends StatelessWidget {
  const _Group(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      CloudySpace.inset,
      CloudySpace.text,
      CloudySpace.inset,
      CloudySpace.point,
    ),
    child: CloudyLabel(text),
  );
}
