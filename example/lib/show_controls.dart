// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls on a page that needs them: a phone's backup. It runs, waits,
// fails for want of a connection and answers questions, so each control is
// seen working, busy, stopped and not possible just now.
//
// PLACEHOLDER(copy): every word on this page.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/way_back.dart';
import 'package:material_ui/material_ui.dart';

/// One folder of the phone.
typedef Folder = ({String name, int photos});

const List<Folder> _folders = [
  (name: 'Camera', photos: 2104),
  (name: 'Screenshots', photos: 861),
  (name: 'Downloads', photos: 345),
];

/// The backup itself: what the page shows and the app keeps.
class Backup extends ChangeNotifier {
  /// Which folders are copied.
  final Set<String> folders = {'Camera', 'Screenshots'};

  /// Whether the computer can be reached.
  bool online = true;

  /// Whether the computer has been asked to start and has not answered.
  bool starting = false;

  /// How much is copied, null while nothing runs.
  double? done;

  /// Whether an answer is being written.
  bool answering = false;

  Timer? _clock;

  /// How many photos the picked folders hold.
  int get photos => _folders
      .where((f) => folders.contains(f.name))
      .fold(0, (sum, f) => sum + f.photos);

  /// Asks the computer to start.
  void start() {
    starting = true;
    notifyListeners();
    _clock = Timer(const Duration(milliseconds: 900), () {
      starting = false;
      done = 0;
      notifyListeners();
      _clock = Timer.periodic(const Duration(milliseconds: 700), (_) {
        final next = done! + 0.08;
        if (next >= 1) return stop();
        done = next;
        notifyListeners();
      });
    });
  }

  /// Ends it.
  void stop() {
    _clock?.cancel();
    starting = false;
    done = null;
    notifyListeners();
  }

  /// Takes [name] in or out.
  void pick(String name, {required bool copied}) {
    copied ? folders.add(name) : folders.remove(name);
    notifyListeners();
  }

  /// Takes every folder in or out.
  void pickAll({required bool copied}) {
    folders.clear();
    if (copied) folders.addAll(_folders.map((f) => f.name));
    notifyListeners();
  }

  /// Loses the connection, or finds it again.
  void connect({required bool on}) {
    online = on;
    if (!on) return stop();
    notifyListeners();
  }

  /// Answers a question, or stops answering.
  void answer({required bool on}) {
    answering = on;
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }
}

/// The page.
class ShowControls extends StatefulWidget {
  /// Constructs the page.
  const ShowControls({super.key});

  @override
  State<ShowControls> createState() => _ShowControlsState();
}

class _ShowControlsState extends State<ShowControls> {
  final Backup _backup = Backup();
  final TextEditingController _question = TextEditingController();
  final FocusNode _field = FocusNode();
  int _quality = 0;
  double _battery = 20;
  bool _charging = false;
  int _earlier = _Earlier.step;
  // Why the last press did nothing, under the button that was pressed.
  String? _why;

  @override
  void dispose() {
    _backup.dispose();
    _question.dispose();
    _field.dispose();
    super.dispose();
  }

  void _ask() {
    _question.clear();
    _backup.answer(on: true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _backup,
    builder: (context, _) => CloudyScreen(
      head: const WayBack(child: _Head()),
      body: (context, padding) => ListView(
        padding: padding + const EdgeInsets.only(top: CloudySpace.between),
        children: [
          _Status(
            backup: _backup,
            why: _why,
            onWhy: (why) => setState(() => _why = why),
            onConnect: (on) {
              _backup.connect(on: on);
              setState(() => _why = null);
            },
          ),
          const _Heading('Folders'),
          _FolderPicks(_backup),
          const _Heading('How'),
          CloudyBlock(
            children: [
              _ControlRow(
                label: 'Size',
                control: CloudySegmented(
                  segments: const ['Original', 'Small'],
                  selectedIndex: _quality,
                  onSelected: (i) => setState(() => _quality = i),
                ),
              ),
              _ControlRow(
                label: 'Only while charging',
                control: CloudyToggle(
                  value: _charging,
                  semanticLabel: 'Only while charging',
                  onChanged: (on) => setState(() => _charging = on),
                ),
              ),
              CloudyBlockRow(
                padding: const EdgeInsets.fromLTRB(
                  CloudySpace.inset,
                  CloudySpace.between,
                  CloudySpace.inset,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Label('Stop below'),
                    CloudySlider(
                      value: _battery,
                      max: 50,
                      step: 5,
                      semanticLabel: 'Stop below, battery',
                      format: (value) => '${value.round()}%',
                      onChanged: (value) => setState(() => _battery = value),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const _Heading('Earlier'),
          _Earlier(
            shown: _earlier,
            onMore: () => setState(() => _earlier += _Earlier.step),
          ),
        ],
      ),
      foot: _Question(
        text: _question,
        field: _field,
        answering: _backup.answering,
        onAsk: _ask,
        onStop: () => _backup.answer(on: false),
      ),
    ),
  );
}

class _Head extends StatelessWidget {
  const _Head();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      start: CloudySpace.text,
      end: CloudySpace.edge,
    ),
    child: Row(
      spacing: CloudySpace.between,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              'Backup',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CloudyType.title.copyWith(
                color: CloudyTokens.of(context).palette.text,
              ),
            ),
          ),
        ),
        CloudyButton(
          icon: CloudyIcons.settings,
          semanticLabel: 'Settings',
          size: CloudyButtonSize.lg,
          variant: CloudyButtonVariant.secondary,
          onPressed: () {},
        ),
      ],
    ),
  );
}

/// What the backup does now, and the one main action of the page. What it says
/// changes where it stands: a press never moves what is under the finger.
class _Status extends StatelessWidget {
  const _Status({
    required this.backup,
    required this.why,
    required this.onWhy,
    required this.onConnect,
  });

  final Backup backup;
  final String? why;
  final ValueChanged<String> onWhy;
  final ValueChanged<bool> onConnect;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final done = backup.done;
    final runs = done != null;
    final photos = backup.photos;
    final copied = ((done ?? 0) * photos).round();
    final name = CloudyType.name.copyWith(
      color: p.text,
      fontFeatures: CloudyType.tnum,
    );
    final note = CloudyType.note.copyWith(
      color: p.text4,
      fontFeatures: CloudyType.tnum,
    );
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CloudySpace.inset,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Either(
                    second: runs,
                    Text('$photos photos to copy', style: name),
                    Text('Copying to desktop', style: name),
                  ),
                  _Either(
                    second: runs || why != null,
                    Text('Last copied on 22 December', style: note),
                    runs || why == null
                        ? Text('$copied of $photos', style: note)
                        : Text(why!, style: note.copyWith(color: p.dangerText)),
                  ),
                ],
              ),
              CloudyProgress(value: done ?? 0, semanticLabel: 'Copied'),
              CloudyUnavailable(
                why: !backup.online
                    ? 'desktop is offline.'
                    : backup.folders.isEmpty
                    ? 'Pick a folder first.'
                    : null,
                onWhy: onWhy,
                child: CloudyButton(
                  label: runs ? 'Stop' : 'Back up now',
                  size: CloudyButtonSize.lg,
                  variant: runs
                      ? CloudyButtonVariant.danger
                      : CloudyButtonVariant.fill,
                  loading: backup.starting,
                  onPressed: runs ? backup.stop : backup.start,
                ),
              ),
              CloudyButton(
                label: 'Remind me tonight',
                variant: CloudyButtonVariant.secondary,
                onPressed: runs || backup.starting ? null : () {},
              ),
            ],
          ),
        ),
        _ControlRow(
          label: 'Connect to desktop',
          control: CloudyToggle(
            value: backup.online,
            semanticLabel: 'Connect to desktop',
            onChanged: onConnect,
          ),
        ),
      ],
    );
  }
}

/// One of two lines at the same place: the one that goes keeps its last words
/// and makes room for the one that comes.
class _Either extends StatefulWidget {
  const _Either(this.one, this.other, {required this.second});

  final Widget one;
  final Widget other;
  final bool second;

  @override
  State<_Either> createState() => _EitherState();
}

class _EitherState extends State<_Either> {
  late Widget _one = widget.one;
  late Widget _other = widget.other;

  @override
  void didUpdateWidget(_Either oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.second ? _other = widget.other : _one = widget.one;
  }

  @override
  Widget build(BuildContext context) => CloudyGlideBuilder(
    to: widget.second ? 1 : 0,
    moves: false,
    builder: (context, share, _) => Stack(
      children: [
        for (final (line, shown) in [
          (_one, 1 - share / 0.6),
          (_other, 1 - (1 - share) / 0.6),
        ])
          ExcludeSemantics(
            excluding: shown <= 0,
            child: Opacity(opacity: shown.clamp(0, 1), child: line),
          ),
      ],
    ),
  );
}

/// Which folders are copied, and all of them at once.
class _FolderPicks extends StatelessWidget {
  const _FolderPicks(this.backup);

  final Backup backup;

  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: CloudySpace.inset,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final picked = backup.folders.length;
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          padding: _padding,
          child: SizedBox(
            width: double.infinity,
            child: CloudyCheckbox(
              label: 'All folders',
              value: switch (picked) {
                0 => false,
                _ when picked == _folders.length => true,
                _ => null,
              },
              onChanged: (on) => backup.pickAll(copied: on),
            ),
          ),
        ),
        for (final folder in _folders)
          CloudyBlockRow(
            key: ValueKey(folder.name),
            padding: _padding,
            child: Row(
              spacing: CloudySpace.inset,
              children: [
                Expanded(
                  child: CloudyCheckbox(
                    label: folder.name,
                    value: backup.folders.contains(folder.name),
                    onChanged: (on) => backup.pick(folder.name, copied: on),
                  ),
                ),
                Text(
                  '${folder.photos}',
                  style: CloudyType.note.copyWith(
                    color: p.text4,
                    fontFeatures: CloudyType.tnum,
                  ),
                ),
              ],
            ),
          ),
        CloudyBlockRow.pressable(
          onPressed: () {},
          semanticLabel: 'Add a folder',
          child: const Row(
            spacing: CloudySpace.inset,
            children: [
              SizedBox.square(
                dimension: 20,
                child: Center(child: CloudyIcon(CloudyIcons.plus)),
              ),
              Expanded(child: _Label('Add a folder')),
            ],
          ),
        ),
      ],
    );
  }
}

/// The backups there were, the newest few and more of them on a press.
class _Earlier extends StatelessWidget {
  const _Earlier({required this.shown, required this.onMore});

  final int shown;
  final VoidCallback onMore;

  static const int _all = 23;

  /// How many come at a time.
  static const int step = 5;

  @override
  Widget build(BuildContext context) => CloudyBlock(
    children: [
      for (var i = 0; i < math.min(shown, _all); i++)
        CloudyRow('${_all - i} December', value: '${120 + 37 * i % 90} photos'),
      if (shown < _all) CloudyRow('Show older', onPressed: onMore),
    ],
  );
}

/// A question about the photos, and the button that sends it or stops the
/// answer.
class _Question extends StatelessWidget {
  const _Question({
    required this.text,
    required this.field,
    required this.answering,
    required this.onAsk,
    required this.onStop,
  });

  final TextEditingController text;
  final FocusNode field;
  final bool answering;
  final VoidCallback onAsk;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) => CloudyBlock(
    children: [
      CloudyBlockRow(
        minHeight: CloudyControls.head,
        padding: const EdgeInsets.all(CloudySpace.nested),
        child: Row(
          spacing: CloudySpace.nested,
          children: [
            Expanded(
              child: CloudyInput(
                controller: text,
                focusNode: field,
                placeholder: 'Ask about your photos',
              ),
            ),
            ValueListenableBuilder(
              valueListenable: text,
              builder: (context, value, _) => CloudySendButton(
                onSend: value.text.trim().isEmpty ? null : onAsk,
                onEmpty: field.requestFocus,
                onStop: answering ? onStop : null,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      CloudySpace.inset,
      CloudySpace.speaker,
      CloudySpace.nested,
      CloudySpace.nested,
    ),
    child: Semantics(
      header: true,
      child: Text(
        name,
        style: CloudyType.group.copyWith(
          color: CloudyTokens.of(context).palette.text3,
        ),
      ),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CloudyType.row.copyWith(
      color: CloudyTokens.of(context).palette.text,
    ),
  );
}

/// A label and its control, the control under it where both do not fit.
class _ControlRow extends StatelessWidget {
  const _ControlRow({required this.label, required this.control});

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => CloudyBlockRow(
    padding: const EdgeInsets.symmetric(
      horizontal: CloudySpace.inset,
      vertical: CloudySpace.nested,
    ),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CloudySpace.inset,
        runSpacing: CloudySpace.nested,
        children: [
          ExcludeSemantics(child: _Label(label)),
          control,
        ],
      ),
    ),
  );
}
