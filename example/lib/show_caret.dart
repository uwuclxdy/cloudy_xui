// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret where he lives: the sessions of a coding assistant with every state,
// the line that says what runs, the account in use and a pull that reads anew
// and puts the first sessions back; under them each of his faces, small and
// large. A tap on a session does what the assistant or the person would do
// next. The switch at the top puts the plain marks in his place.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
// Only the gallery sets the pace of the writing.
// ignore: implementation_imports
import 'package:cloudy_xui/src/arriving_text.dart' show CloudyWritingSample;
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class _Session {
  const _Session(this.id, this.name, this.note, this.time, this.state);

  final String id;
  final String name;
  final String note;
  final String time;
  final CloudyMarkState state;

  CloudyTone? get tone => switch (state) {
    CloudyMarkState.waiting => CloudyTone.needsYou,
    CloudyMarkState.working => CloudyTone.plain,
    CloudyMarkState.stopped => CloudyTone.stopped,
    _ => null,
  };

  // What comes next: the assistant finishes, or the person reads.
  _Session get next {
    // PLACEHOLDER(copy)
    final (state, note) = switch (this.state) {
      CloudyMarkState.waiting => (
        CloudyMarkState.working,
        'Running. Tap to finish it.',
      ),
      CloudyMarkState.working => (CloudyMarkState.done, 'All tests pass.'),
      CloudyMarkState.unread => (CloudyMarkState.done, 'Read'),
      CloudyMarkState.done => (
        CloudyMarkState.unread,
        'New answer. Tap to read it.',
      ),
      CloudyMarkState.stopped => (
        CloudyMarkState.waiting,
        'Delete the old migration?',
      ),
      CloudyMarkState.ended => (
        CloudyMarkState.unknown,
        'The computer is offline.',
      ),
      CloudyMarkState.unknown => (CloudyMarkState.stopped, 'The disk is full.'),
    };
    return _Session(id, name, note, 'now', state);
  }
}

// PLACEHOLDER(copy)
const List<_Session> _sessions = [
  _Session(
    'login',
    'Fix the login loop',
    'Delete the old migration?',
    '1 min',
    CloudyMarkState.waiting,
  ),
  _Session(
    'invoice',
    'Invoice as a PDF',
    'New answer. Tap to read it.',
    '1 min',
    CloudyMarkState.unread,
  ),
  _Session(
    'search',
    'Faster search',
    'Running. Tap to finish it.',
    'now',
    CloudyMarkState.working,
  ),
  _Session(
    'dark',
    'Dark theme for the shop',
    'Read',
    'Mon',
    CloudyMarkState.done,
  ),
  _Session(
    'photos',
    'Import photos',
    'Resizing 212 pictures',
    'now',
    CloudyMarkState.working,
  ),
  _Session(
    'backup',
    'Nightly backup',
    'The disk is full.',
    '20 min',
    CloudyMarkState.stopped,
  ),
  _Session(
    'prices',
    'Move the price list',
    'The folder is gone.',
    'Sun',
    CloudyMarkState.ended,
  ),
  _Session(
    'maps',
    'Offline maps',
    'The computer is offline.',
    'Sat',
    CloudyMarkState.unknown,
  ),
  _Session('fonts', 'Smaller fonts', 'Merged', 'Fri', CloudyMarkState.done),
  _Session('mail', 'Mail to customers', 'Merged', 'Fri', CloudyMarkState.done),
  _Session('icons', 'New icons', 'Merged', 'Thu', CloudyMarkState.done),
  _Session('cart', 'Empty cart', 'Merged', 'Thu', CloudyMarkState.done),
  _Session('taxes', 'Taxes for 2027', 'Merged', 'Wed', CloudyMarkState.done),
  _Session('logs', 'Shorter logs', 'Merged', 'Wed', CloudyMarkState.ended),
  _Session('stock', 'Count the stock', 'Merged', 'Tue', CloudyMarkState.done),
  _Session('links', 'Broken links', 'Merged', 'Tue', CloudyMarkState.done),
  _Session('start', 'Faster start', 'Merged', '2 Dec', CloudyMarkState.done),
  _Session('forms', 'Longer names', 'Merged', '1 Dec', CloudyMarkState.done),
  _Session('print', 'Print a label', 'Merged', '1 Dec', CloudyMarkState.ended),
  _Session('hours', 'Opening hours', 'Merged', '30 Nov', CloudyMarkState.done),
];

/// The screen.
class ShowCaret extends StatefulWidget {
  /// Constructs the screen.
  const ShowCaret({super.key});

  @override
  State<ShowCaret> createState() => _ShowCaretState();
}

class _ShowCaretState extends State<ShowCaret> {
  List<_Session> _list = _sessions;
  bool _small = true;
  bool _work = true;
  bool _worked = false;

  // Every second time the computer does not answer.
  Future<bool> _read() async {
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    _worked = !_worked;
    if (_worked && mounted) setState(() => _list = _sessions);
    return _worked;
  }

  void _goOn(_Session session) => setState(
    () => _list = [for (final s in _list) s.id == session.id ? s.next : s],
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyMascot(
      small: _small,
      marks: true,
      child: CloudyScreen(
        head: CloudyTopBar(
          title: 'Sessions', // PLACEHOLDER(copy)
          onBack: wayBack(context),
        ),
        body: (context, padding) {
          final sides = EdgeInsets.only(
            left: padding.left,
            right: padding.right,
          );
          Widget section(Widget child) => SliverPadding(
            padding: sides + const EdgeInsets.only(bottom: CloudySpace.part),
            sliver: SliverToBoxAdapter(child: child),
          );
          return CloudyPullToRefresh(
            onRefresh: _read,
            child: CustomScrollView(
              slivers: [
                section(const _Writing()),
                section(
                  CloudyBlock(
                    children: [
                      // PLACEHOLDER(copy)
                      CloudySettingRow(
                        label: 'Caret for the plain marks',
                        value: _small,
                        onChanged: (on) => setState(() => _small = on),
                      ),
                    ],
                  ),
                ),
                section(
                  CloudyBlock(
                    children: [
                      _AccountRow(
                        name: _work ? 'Work' : 'Personal',
                        onPressed: () => setState(() => _work = !_work),
                      ),
                      const _RunningRow(),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: sides,
                  sliver: CloudyGlideList<_Session>.sliver(
                    items: _list,
                    idOf: (session) => session.id,
                    toneOf: (session) => session.tone,
                    builder: (context, session) => CloudyListRow(
                      mark: CloudyStateMark(session.state),
                      title: session.name,
                      time: session.time,
                      note: session.note,
                      semanticLabel:
                          '${session.name}, ${session.state.words}, '
                          '${session.note}, ${session.time}',
                      onPressed: () => _goOn(session),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: CloudySpace.part),
                ),
                section(const _Faces()),
                section(
                  CloudyBlock(
                    children: [
                      CloudyBlockRow(
                        child: Row(
                          spacing: CloudySpace.inset,
                          children: [
                            CloudyBigCaret(
                              size: CloudyControls.button,
                              fallback: const _QuietIcon(CloudyIcons.info),
                            ),
                            Expanded(
                              child: Text(
                                'Version', // PLACEHOLDER(copy)
                                style: CloudyType.row.copyWith(color: p.text),
                              ),
                            ),
                            Text(
                              '2.4.0',
                              style: CloudyType.note.copyWith(color: p.text4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: padding.bottom)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Writing extends StatefulWidget {
  const _Writing();

  @override
  State<_Writing> createState() => _WritingState();
}

class _WritingState extends State<_Writing> {
  // PLACEHOLDER(copy)
  static const _answer =
      'The backup took longer because two jobs were reading the same disk. '
      'I moved the photo backup to five in the morning. Now the first job '
      'has time to finish before the second one starts.';

  double _pace = 200;
  int _round = 0;
  Timer? _again;

  void _written() {
    _again?.cancel();
    _again = Timer(const Duration(milliseconds: 800), () {
      setState(() => _round++);
    });
  }

  ScrollPosition? _list;
  bool _hidden = false;

  void _scroll() {
    final box = context.findRenderObject()! as RenderBox;
    if (!box.hasSize) return;
    // The sample is the first sliver. A scroll listener runs before the
    // new scroll offset has reached the box's paint transform.
    final hidden = _list!.pixels >= box.size.height;
    if (hidden == _hidden) return;
    if (hidden) _again?.cancel();
    setState(() => _hidden = hidden);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _list?.removeListener(_scroll);
    _list = Scrollable.of(context).position..addListener(_scroll);
    if (cloudyReduceMotion(context) || !TickerMode.valuesOf(context).enabled) {
      _again?.cancel();
    }
  }

  @override
  void dispose() {
    _list?.removeListener(_scroll);
    _again?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = cloudyReduceMotion(context);
    final runs = !still && !_hidden && TickerMode.valuesOf(context).enabled;
    final words = Text(
      _answer,
      style: CloudyType.row.copyWith(
        color: CloudyTokens.of(context).palette.text,
      ),
    );
    return CloudyBlock(
      children: [
        if (!still)
          CloudySettingRow(
            label: 'Letters per second', // PLACEHOLDER(copy)
            slider: CloudySlider(
              min: 10,
              max: 1200,
              step: 10,
              value: _pace,
              onChanged: (value) => setState(() {
                _pace = value;
                if (_again?.isActive ?? false) {
                  _again!.cancel();
                  _round++;
                }
              }),
            ),
          ),
        CloudyBlockRow(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: runs
                ? CloudyWritingSample(
                    key: ValueKey(_round),
                    pace: _pace,
                    onWritten: _written,
                    child: words,
                  )
                : words,
          ),
        ),
      ],
    );
  }
}

extension on CloudyMarkState {
  // PLACEHOLDER(copy)
  String get words => switch (this) {
    CloudyMarkState.waiting => 'needs you',
    CloudyMarkState.working => 'running',
    CloudyMarkState.done => 'done',
    CloudyMarkState.unread => 'done, not read yet',
    CloudyMarkState.stopped => 'stopped',
    CloudyMarkState.ended => 'ended',
    CloudyMarkState.unknown => 'state unknown',
  };
}

class _QuietIcon extends StatelessWidget {
  const _QuietIcon(this.icon);

  final CloudyIcons icon;

  @override
  Widget build(BuildContext context) => IconTheme.merge(
    data: IconThemeData(color: CloudyTokens.of(context).palette.text3),
    child: CloudyIcon(icon),
  );
}

/// The account in use; a tap takes the other one.
class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.name, required this.onPressed});

  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyBlockRow.pressable(
      onPressed: onPressed,
      semanticLabel: 'Account, $name', // PLACEHOLDER(copy)
      child: Row(
        spacing: CloudySpace.inset,
        children: [
          CloudyCaret(
            size: 24,
            rests: true,
            turns: name,
            fallback: const _QuietIcon(CloudyIcons.user),
          ),
          Expanded(
            child: Text(
              'Account', // PLACEHOLDER(copy)
              style: CloudyType.row.copyWith(color: p.text),
            ),
          ),
          _Said(
            name,
            color: p.text4,
            alignment: AlignmentDirectional.centerEnd,
          ),
        ],
      ),
    );
  }
}

/// Words that cross over when they change, as he does beside them.
class _Said extends StatelessWidget {
  const _Said(
    this.words, {
    required this.color,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final String words;
  final Color color;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: CloudyMotion.near,
    layoutBuilder: (now, before) =>
        Stack(alignment: alignment, children: [...before, ?now]),
    child: Text(
      words,
      key: ValueKey(words),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: CloudyType.note.copyWith(color: color),
    ),
  );
}

/// What the assistant does right now, a step after the other.
class _RunningRow extends StatefulWidget {
  const _RunningRow();

  @override
  State<_RunningRow> createState() => _RunningRowState();
}

class _RunningRowState extends State<_RunningRow> {
  // PLACEHOLDER(copy)
  static const List<(CloudyCaretMood, String)> _steps = [
    (CloudyCaretMood.working, 'Reading search_index.dart'),
    (CloudyCaretMood.tool, 'Running 48 tests'),
    (CloudyCaretMood.working, 'Reading the results'),
    (CloudyCaretMood.tool, 'Editing search_index.dart'),
  ];

  int _step = 0;
  late final Timer _next = Timer.periodic(
    const Duration(seconds: 5),
    (_) => setState(() => _step = (_step + 1) % _steps.length),
  );

  @override
  void initState() {
    super.initState();
    _next;
  }

  @override
  void dispose() {
    _next.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (mood, words) = _steps[_step];
    return CloudyBlockRow(
      child: Row(
        spacing: CloudySpace.inset,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(24),
            child: Center(child: CloudyCaret(mood: mood)),
          ),
          Expanded(
            child: _Said(words, color: CloudyTokens.of(context).palette.text3),
          ),
        ],
      ),
    );
  }
}

/// Every face large, at its real size, and the plain mark it stands for.
class _Faces extends StatelessWidget {
  const _Faces();

  // PLACEHOLDER(copy)
  static const List<(CloudyCaretMood, CloudyMarkState?, String, String)>
  _faces = [
    (
      CloudyCaretMood.waiting,
      CloudyMarkState.waiting,
      'Needs you',
      'Looks up and nods',
    ),
    (
      CloudyCaretMood.working,
      CloudyMarkState.working,
      'Running',
      'Reads line after line',
    ),
    (
      CloudyCaretMood.unread,
      CloudyMarkState.unread,
      'New answer',
      'Glad with one eye, hops',
    ),
    (CloudyCaretMood.tool, null, 'Uses a tool', 'Lays his ears back'),
    (
      CloudyCaretMood.done,
      CloudyMarkState.done,
      'Done and read',
      'Glad for a second, then rests',
    ),
    (
      CloudyCaretMood.stopped,
      CloudyMarkState.stopped,
      'Stopped',
      'His ears hang',
    ),
    (
      CloudyCaretMood.ended,
      CloudyMarkState.ended,
      'Ended',
      'Breathes in his sleep',
    ),
    (
      CloudyCaretMood.unknown,
      CloudyMarkState.unknown,
      'Unknown',
      'Lays his head aside',
    ),
    (CloudyCaretMood.idle, null, 'Nothing to do', 'Looks about'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CloudySpace.inset,
            0,
            CloudySpace.inset,
            CloudySpace.between,
          ),
          child: const CloudyLabel('His faces'), // PLACEHOLDER(copy)
        ),
        CloudyBlock(
          children: [
            for (final (mood, state, name, says) in _faces)
              CloudyBlockRow(
                minHeight: CloudyControls.rowStory,
                child: Row(
                  spacing: CloudySpace.inset,
                  children: [
                    SizedBox.square(
                      dimension: 72,
                      child: CloudyMascot(
                        child: FittedBox(
                          child: CloudyCaret(mood: mood, size: 32),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: CloudyType.row.copyWith(color: p.text),
                          ),
                          Text(
                            says,
                            style: CloudyType.note.copyWith(color: p.text4),
                          ),
                        ],
                      ),
                    ),
                    CloudyMascot(child: CloudyCaret(mood: mood)),
                    CloudyMascot(
                      small: false,
                      child: state == null
                          ? SizedBox(
                              width: MediaQuery.textScalerOf(context).scale(20),
                            )
                          : CloudyStateMark(state),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
