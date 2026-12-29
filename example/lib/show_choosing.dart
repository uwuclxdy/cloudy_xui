// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A library of recordings: everything a person picks from, where an app has
// it. Rows with a menu of their own, a search and a menu of checks that narrow
// them, what `+` offers, and one of several with what each means.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

/// One recording.
@immutable
class Recording {
  /// Constructs a recording.
  const Recording(this.id, this.name, this.meta, this.tags);

  /// Its identity.
  final int id;

  /// Its name.
  final String name;

  /// When, and how long.
  final String meta;

  /// What it is filed under.
  final Set<String> tags;
}

// PLACEHOLDER(copy): every word on this screen.
const List<Recording> _all = [
  Recording(1, 'Standup, Monday', 'Today, 12 min', {'Work', 'Shared'}),
  Recording(2, 'Bassline idea', 'Yesterday, 48 s', {'Music'}),
  Recording(3, 'Interview with Mira', 'Tuesday, 41 min', {'Work'}),
  Recording(4, 'Rain on the roof', 'Tuesday, 9 min', {'Field'}),
  Recording(5, 'Chorus, take 4', 'Last week, 3 min', {'Music', 'Shared'}),
  Recording(6, 'Shopping list', 'Last week, 20 s', {'Private'}),
  Recording(7, 'Lecture on tides', '2 October, 1 h 12 min', {'Study'}),
  Recording(8, 'Train station', '30 September, 6 min', {'Field'}),
  Recording(9, 'Piano, left hand', '28 September, 4 min', {'Music'}),
  Recording(10, 'Call with the bank', '21 September, 17 min', {'Private'}),
];

const Map<String, String> _tags = {
  'Work': 'Work',
  'Music': 'Music',
  'Field': 'Field recordings',
  'Study': 'Study',
  'Shared': 'Shared with others',
  'Private': 'Private',
};

/// How much of the sound is kept.
enum Quality {
  /// For words.
  speech,

  /// For most things.
  balanced,

  /// For music.
  full,
}

/// How the list is ordered.
enum Order {
  /// The newest first.
  newest,

  /// The longest first.
  longest,

  /// By name.
  name,
}

/// The library.
class ChoosingPage extends StatefulWidget {
  /// Constructs the page.
  const ChoosingPage({super.key});

  @override
  State<ChoosingPage> createState() => _ChoosingPageState();
}

class _ChoosingPageState extends State<ChoosingPage> {
  List<Recording> _kept = _all;
  final Set<String> _ticked = {};
  String _words = '';
  Order _order = Order.newest;
  Quality _quality = Quality.balanced;

  Iterable<Recording> get _shown {
    final words = _words.trim().toLowerCase();
    final shown = [
      for (final r in _kept)
        if (r.name.toLowerCase().contains(words) &&
            _ticked.every(r.tags.contains))
          r,
    ];
    if (_order == Order.name) shown.sort((a, b) => a.name.compareTo(b.name));
    return shown;
  }

  void _delete(Recording recording) => setState(
    () => _kept = [
      for (final r in _kept)
        if (r.id != recording.id) r,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final shown = _shown.toList();
    return CloudyScreen(
      head: CloudyTopBar(
        title: 'Recordings',
        actions: [
          CloudyBarItem(
            icon: CloudyIcons.info,
            label: 'Space left',
            panel: (_) => const SizedBox(
              width: 260,
              child: CloudyRow(
                '3.1 GB left',
                note: 'About 50 hours of speech, or 9 hours of music.',
              ),
            ),
          ),
        ],
      ),
      body: (context, padding) => CustomScrollView(
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Row(
                    spacing: CloudySpace.between,
                    children: [
                      Expanded(
                        child: CloudySearchField(
                          placeholder: 'Search recordings',
                          semanticLabel: 'Search recordings',
                          onChanged: (words) => setState(() => _words = words),
                        ),
                      ),
                      CloudyButton(
                        label: _ticked.isEmpty
                            ? 'Tags'
                            : 'Tags ${_ticked.length}',
                        icon: CloudyIcons.filter,
                        variant: CloudyButtonVariant.secondary,
                        menu: [
                          for (final MapEntry(key: id, value: name)
                              in _tags.entries)
                            CloudyMenuItem(
                              label: name,
                              checked: _ticked.contains(id),
                              onToggled: (on) => setState(
                                () => on ? _ticked.add(id) : _ticked.remove(id),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: CloudySpace.between),
                  CloudyBlock(
                    children: [
                      CloudyBlockRow(
                        // In large text the pick goes under its label.
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: CloudySpace.inset,
                            children: [
                              Text(
                                'Order',
                                style: CloudyType.row.copyWith(color: p.text),
                              ),
                              CloudySelect<Order>(
                                value: _order,
                                semanticLabel: 'Order',
                                onChanged: (order) =>
                                    setState(() => _order = order),
                                options: const [
                                  CloudySelectOption(
                                    value: Order.newest,
                                    label: 'Newest first',
                                  ),
                                  CloudySelectOption(
                                    value: Order.longest,
                                    label: 'Longest first',
                                    note: 'Not for a list with filters',
                                    enabled: false,
                                  ),
                                  CloudySelectOption(
                                    value: Order.name,
                                    label: 'By name',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CloudySpace.between),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: padding.copyWith(top: 0),
            sliver: CloudyGlideList<Recording?>.sliver(
              items: shown.isEmpty ? const [null] : shown,
              idOf: (recording) => recording?.id ?? #empty,
              toneOf: (recording) =>
                  recording == null ? null : CloudyTone.plain,
              builder: (context, recording) => recording == null
                  ? Padding(
                      padding: const EdgeInsets.all(CloudySpace.inset),
                      child: Text(
                        'Nothing here goes by all of these tags.',
                        style: CloudyType.reading.copyWith(color: p.text3),
                      ),
                    )
                  : _RecordingRow(
                      recording,
                      key: ValueKey(recording.id),
                      onDelete: () => _delete(recording),
                    ),
            ),
          ),
        ],
      ),
      foot: _Foot(
        quality: _quality,
        onQuality: (quality) => setState(() => _quality = quality),
      ),
    );
  }
}

class _RecordingRow extends StatefulWidget {
  const _RecordingRow(this.recording, {required this.onDelete, super.key});

  final Recording recording;
  final VoidCallback onDelete;

  @override
  State<_RecordingRow> createState() => _RecordingRowState();
}

class _RecordingRowState extends State<_RecordingRow> {
  bool _starred = false;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final recording = widget.recording;
    return CloudyBlockRow(
      minHeight: CloudyControls.rowNamed,
      padding: const EdgeInsetsDirectional.only(start: CloudySpace.inset),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: CloudySpace.edge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recording.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CloudyType.name.copyWith(color: p.text),
                  ),
                  Text(
                    recording.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CloudyType.note.copyWith(color: p.text4),
                  ),
                ],
              ),
            ),
          ),
          _IconButton(
            icon: CloudyIcons.more,
            label: 'More for ${recording.name}',
            menu: [
              CloudyMenuItem(
                label: 'Keep at the top',
                checked: _starred,
                onToggled: (on) => setState(() => _starred = on),
              ),
              const CloudyMenuDivider(),
              CloudyMenuItem(
                label: 'Rename',
                icon: CloudyIcons.edit,
                onPressed: () {},
              ),
              CloudyMenuItem(
                label: 'Copy the text',
                note: 'As far as it is written down',
                icon: CloudyIcons.copy,
                onPressed: () {},
              ),
              CloudyMenuItem(
                label: 'Delete',
                icon: CloudyIcons.trash,
                danger: true,
                onPressed: widget.onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QualityList extends StatelessWidget {
  const _QualityList({required this.value, required this.onChanged});

  final Quality value;
  final ValueChanged<Quality> onChanged;

  @override
  Widget build(BuildContext context) => CloudyChoices<Quality>(
    value: value,
    onChanged: onChanged,
    onSeen: () => Navigator.pop(context),
    semanticLabel: 'Sound quality',
    options: const [
      CloudySelectOption(
        value: Quality.speech,
        label: 'Speech',
        note: 'Small files, clear words',
      ),
      CloudySelectOption(
        value: Quality.balanced,
        label: 'Balanced',
        note: 'Good for most things',
      ),
      CloudySelectOption(
        value: Quality.full,
        label: 'Everything',
        note: 'Ten times the space, for music',
      ),
    ],
  );
}

class _Foot extends StatelessWidget {
  const _Foot({required this.quality, required this.onQuality});

  final Quality quality;
  final ValueChanged<Quality> onQuality;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyBlock(
      children: [
        CloudyBlockRow(
          minHeight: CloudyControls.head,
          padding: const EdgeInsets.all(CloudySpace.nested),
          child: Row(
            children: [
              _IconButton(
                size: CloudyControls.button,
                icon: CloudyIcons.plus,
                label: 'Add',
                menu: [
                  CloudyMenuItem(
                    label: 'A sound file',
                    icon: CloudyIcons.file,
                    onPressed: () {},
                  ),
                  CloudyMenuItem(
                    label: 'A folder',
                    icon: CloudyIcons.folder,
                    onPressed: () {},
                  ),
                ],
              ),
              const SizedBox(width: CloudySpace.nested),
              Expanded(
                child: TextField(
                  style: CloudyType.reading.copyWith(color: p.text),
                  decoration: InputDecoration(
                    hintText: 'Name the next one',
                    hintStyle: CloudyType.reading.copyWith(color: p.text4),
                    isCollapsed: true,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: CloudySpace.inset,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              _IconButton(
                size: CloudyControls.button,
                icon: CloudyIcons.settings,
                label: 'Sound quality',
                panel: (_) =>
                    _QualityList(value: quality, onChanged: onQuality),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.label,
    this.menu,
    this.panel,
    this.size = CloudyControls.hit,
  });

  final double size;
  final CloudyIcons icon;
  final String label;
  final List<CloudyMenuEntry>? menu;
  final WidgetBuilder? panel;

  @override
  Widget build(BuildContext context) => CloudyPressable(
    menu: menu,
    panel: panel,
    semanticLabel: label,
    child: SizedBox.square(
      dimension: size,
      child: Center(
        child: IconTheme(
          data: IconThemeData(
            color: CloudyTokens.of(context).palette.text3,
            size: 18,
          ),
          child: CloudyIcon(icon),
        ),
      ),
    ),
  );
}
